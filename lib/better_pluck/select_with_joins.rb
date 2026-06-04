module BetterPluck::SelectWithJoins
  extend ActiveSupport::Concern

  class_methods do
    # extended select, allowing to write custom select queries in short format
    # Article.select_with_joins(:id, :name, author: :name).first.author_name
    def select_with_joins(*args)
      fields_data = args.extract_options!
      base_columns = args

      base_key = self.table_name.singularize.to_sym

      # Default to base_table.* if no base columns specified anywhere
      if base_columns.empty? && !fields_data.key?(base_key)
        base_columns = ["*"]
      end

      select_clause = []

      # Handle base columns (no alias)
      base_columns.each do |col|
        if col.to_s == "*"
          select_clause << "#{self.table_name}.*"
        else
          select_clause << "#{self.table_name}.#{col}"
        end
      end

      # Handle hash columns (with alias)
      fields_data.each do |table, cols|
        is_base_table = (table.to_s == self.table_name.singularize)
        table_name = is_base_table ? self.table_name : table.to_s.pluralize

        if cols.to_s == "*"
          select_clause << "#{table_name}.*"
        else
          Array(cols).each do |col|
            select_clause << "#{table_name}.#{col} AS #{table}_#{col}"
          end
        end
      end

      # 2. Identify tables that need joining
      joins_to_make = fields_data.keys.reject { |k| k.to_sym == base_key }

      # 3. Apply left_joins and select
      left_joins(joins_to_make).select(select_clause)
    end
  end
end
