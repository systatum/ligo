module Ligo
  # Base class for all Ligo schemas.
  #
  # Schemas can declare fields that must not be auto-applied by merge-patch
  # handling with `skip`:
  #
  # ```
  # class UserAdminSchema < Ligo::Schema
  #   skip :role, :active
  # end
  # ```
  abstract class Schema < Marten::Schema
    @@patch_skipped_fields = Set(String).new

    macro inherited
      @@patch_skipped_fields = Set(String).new
    end

    # Returns the field names that must not be auto-applied by merge-patch.
    def self.skipped_fields : Set(String)
      @@patch_skipped_fields
    end

    # Marks schema fields as manual-only for merge-patch application.
    def self.skip(*fields : String | Symbol) : Nil
      fields.each { |field| @@patch_skipped_fields << field.to_s }
    end
  end
end
