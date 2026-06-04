require "better_pluck/version"
require "better_pluck/pluck_with_methods"
require "better_pluck/select_with_joins"

module BetterPluck
end

ActiveSupport.on_load(:active_record) do
  include BetterPluck::PluckWithMethods
  include BetterPluck::SelectWithJoins
end
