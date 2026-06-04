require "better_pluck/version"
require "better_pluck/struct_pluck"
require "better_pluck/select_with_joins"

module BetterPluck
end

ActiveSupport.on_load(:active_record) do
  include BetterPluck::StructPluck
  include BetterPluck::SelectWithJoins
end
