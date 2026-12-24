# Common base model for Ligo records that use `Ligo::ModelFunctions`.
abstract class Ligo::Model < Marten::Model
  include ModelFunctions
  include Ligo::JsonnLists
end
