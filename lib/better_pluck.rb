require "better_pluck/version"
require "better_pluck/pluck_with_methods"

module BetterPluck
end

ActiveSupport.on_load(:active_record) do
  include BetterPluck::PluckWithMethods
end
