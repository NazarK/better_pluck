# this module is supposed to be included in ActiveRecord descendants
# to reduce ram usage by converting arrays of AR objects to Struct objects
# in particular for dropdown lists (in f.input collection: Article.struct_pluck(:id,:name,:email), as: :select)
# also takes associations display_name from their ActiveRecord class
# usage: zones = Zone.struct_pluck_with_display_name(:id,:name, partner: [:имя,:email], location: [:name])
# zones.first.display_name, zones.first.partner.display_name

#struct_pluck method also available where you can list any fields and methods
#example: articles = Article.struct_pluck(:id, :name, :email, :name_on_site, author: [:name, :email,:display_name])
#
#in returned result you can use:
#article.first.name_on_site, article.first.author.email, articles.first.author.display_name etc.
#
#returned structure is much cheaper (in terms of memory usage) than ActiveRecord objects, about 3 times less memory usage

#NK 2026-10-13, done with Gemini AI

module BetterPluck::StructPluck
  extend ActiveSupport::Concern

  # Use Concurrent::Map for thread-safe caching across multiple Puma threads
  STRUCT_CLASSES = Concurrent::Map.new

  class_methods do

    # usage: zones = Zone.struct_pluck(:id, :name, :display_name, partner: [:имя, :email, :display_name], location: [:name, :display_name])
    def struct_pluck(*fields_and_methods)
      require "method_source" unless defined?(MethodSource)

      metadata = _struct_pluck_parse_fields(self, fields_and_methods)
      pluck_columns = []
      _struct_pluck_build_columns(self, metadata, pluck_columns, self.table_name)

      joins_arg = _struct_pluck_build_joins(metadata)

      query = joins_arg.present? ? left_joins(joins_arg) : all
      raw_rows = query.pluck(*pluck_columns)

      # Root struct class
      root_struct_klass = _struct_pluck_get_struct(metadata)

      raw_rows.map do |row|
        row_data = row.is_a?(Array) ? row.dup : [row]
        _struct_pluck_instantiate(root_struct_klass, metadata, row_data)
      end
    end

    alias_method :pluck_with_methods, :struct_pluck

    # usage: zones = Zone.struct_pluck_with_display_name(:id,:name, partner: [:имя,:email], location: [:name])
    # zones.first.display_name, zones.first.partner.display_name
    def struct_pluck_with_display_name(*fields_and_methods)
      fields_and_methods << :display_name unless fields_and_methods.include?(:display_name)

      processed_params = fields_and_methods.map do |arg|
        if arg.is_a?(Hash)
          arg.each_with_object({}) do |(assoc, fields), hash|
            fields = Array(fields).dup
            fields << :display_name unless fields.include?(:display_name)
            hash[assoc] = fields
          end
        else
          arg
        end
      end

      struct_pluck(*processed_params)
    end

    alias_method :pluck_with_display_name, :struct_pluck_with_display_name

    private

    def _struct_pluck_parse_fields(klass, fields)
      db_columns = []
      methods = {}
      associations = {}
      all_fields = []

      available_columns = klass.column_names.map(&:to_sym) rescue []

      # Sort fields to ensure deterministic cache key and struct structure
      # Symbols first, then hashes (associations) sorted by their first key
      sorted_fields = Array(fields).sort_by { |f| f.is_a?(Hash) ? [1, f.keys.first.to_s] : [0, f.to_s] }

      sorted_fields.each do |item|
        if item.is_a?(Hash)
          # Sort association keys within the hash
          item.keys.sort_by(&:to_s).each do |assoc_name|
            assoc_fields = item[assoc_name]
            assoc_reflection = klass.reflect_on_association(assoc_name)
            if assoc_reflection
              associations[assoc_name.to_sym] = _struct_pluck_parse_fields(assoc_reflection.klass, Array(assoc_fields))
              all_fields << assoc_name.to_sym
            end
          end
        else
          name = item.to_sym
          all_fields << name
          if available_columns.include?(name)
            db_columns << name
          else
            begin
              source = klass.instance_method(name).source
              methods[name] = source
            rescue
              # Treat as db column if not a method or source not found
              db_columns << name
            end
          end
        end
      end

      {
        klass_name: klass.name,
        db_columns: db_columns,
        methods: methods,
        associations: associations,
        all_fields: all_fields,
        total_db_columns: db_columns.size + associations.values.sum { |a| a[:total_db_columns] }
      }
    end

    def _struct_pluck_build_columns(klass, metadata, list, table_alias)
      metadata[:db_columns].each do |col|
        list << Arel.sql("#{klass.connection.quote_table_name(table_alias)}.#{col}")
      end

      metadata[:associations].each do |assoc_name, sub_metadata|
        assoc_reflection = klass.reflect_on_association(assoc_name)
        # AR's left_joins usually uses the table name for the join alias unless there's a collision
        _struct_pluck_build_columns(assoc_reflection.klass, sub_metadata, list, assoc_reflection.table_name)
      end
    end

    def _struct_pluck_build_joins(metadata)
      return nil if metadata[:associations].empty?

      joins = metadata[:associations].map do |assoc_name, sub_metadata|
        sub_joins = _struct_pluck_build_joins(sub_metadata)
        if sub_joins
          { assoc_name => sub_joins }
        else
          assoc_name
        end
      end

      joins.size == 1 ? joins.first : joins
    end

    def _struct_pluck_get_struct(metadata)
      metadata[:struct_klass] ||= begin
        # 1st list: database fields and associations
        # 2nd list: virtual methods (copied from ActiveRecord)
        db_and_assoc = metadata[:all_fields] - metadata[:methods].keys
        metadata[:fields] = db_and_assoc
        cache_key = [metadata[:klass_name], db_and_assoc, metadata[:methods].keys]

        STRUCT_CLASSES.compute_if_absent(cache_key) do
          puts metadata[:all_fields]
          puts db_and_assoc
          struct_klass = Struct.new(*metadata[:fields])
          metadata[:methods].each do |name, source|
            struct_klass.class_eval(source)
          end
          struct_klass
        end
      end
    end

    def _struct_pluck_instantiate(struct_klass, metadata, row_data)
      args = metadata[:fields].map do |field|
        if metadata[:db_columns].include?(field)
          row_data.shift
        elsif (sub_metadata = metadata[:associations][field])
          sub_struct_klass = _struct_pluck_get_struct(sub_metadata)
          sub_col_count = sub_metadata[:total_db_columns]

          if row_data[0...sub_col_count].all?(&:nil?)
            row_data.shift(sub_col_count)
            nil
          else
            _struct_pluck_instantiate(sub_struct_klass, sub_metadata, row_data)
          end
        else
          nil # Method field
        end
      end
      struct_klass.new(*args)
    end

  end
end
