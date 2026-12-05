# Helpers shared by Ligo models and models that inherit from another framework
# base class (for example `Ligo::User`, which inherits from `MartenAuth::User`).
module Ligo::ModelFunctions
  # Returns the record's primary key, raising if it is not set.
  def id!
    id.not_nil!
  end
end
