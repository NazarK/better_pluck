module BetterPluck::SelectOnly
  extend ActiveSupport::Concern

  class_methods do
    #extended select, allowing to write custom select queries in short format
    #Article.select_only(author: [:id, :name]).first.author_name
    def select_only(fields_data = {})
      # Ensure the base model is included in fields_data if missing
      base_key = self.table_name.singularize.to_sym
      fields_data[base_key] = "*" unless fields_data.key?(base_key)

      # 1. Build the select clause
      select_clause = fields_data.map do |table, cols|
        table_name = (table.to_s == self.table_name.singularize) ? self.table_name : table.to_s.pluralize

        if cols == "*"
          "#{table_name}.*"
        else
          Array(cols).map { |col| "#{table_name}.#{col} AS #{table}_#{col}" }
        end
      end.flatten

      # 2. Identify tables that need joining
      joins_to_make = fields_data.keys.reject { |k| k.to_sym == base_key }

      # 3. Apply left_joins and select
      left_joins(joins_to_make).select(select_clause)
    end
  end
end
