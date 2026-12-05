module Ligo
  # Base class for all Ligo schemas.
  #
  # `Ligo::Schema` adds merge-patch support on top of `Marten::Schema`. Schemas
  # can opt out of auto-applying specific fields with `skip`:
  #
  # ```
  # class UserAdminSchema < Ligo::Schema
  #   skip :role, :active
  # end
  # ```
  #
  # Skipped fields are never inferred from model metadata and are treated as
  # intentionally handled in strict mode. A patch block can still assign them
  # when the flow explicitly allows it.
  abstract class Schema < Marten::Schema
    include PatchableSchema

    @@patch_skipped_fields = Set(String).new

    macro inherited
      @@patch_skipped_fields = Set(String).new
    end

    # Returns the field names that must not be auto-applied by merge-patch.
    def self.skipped_fields : Set(String)
      @@patch_skipped_fields
    end

    # Marks schema fields as manual-only for merge-patch application.
    #
    # A skipped field is consumed but not auto-applied. This also prevents strict
    # mode from reporting the field as unhandled.
    def self.skip(*fields : String | Symbol) : Nil
      fields.each { |field| @@patch_skipped_fields << field.to_s }
    end

    # Validates the payload and applies it to `record` when possible.
    #
    # The schema instance is returned even when validation or patch application
    # fails. Callers should check `schema.errors.empty?` after this method returns.
    def self.apply(
      data : Marten::Schema::AnyDataHash,
      *,
      into record : Marten::DB::Model,
      strict : Bool = true,
    )
      apply(data, into: record, strict: strict) { |_plan| }
    end

    # :ditto:
    def self.apply(
      data : Marten::Schema::AnyDataHash,
      *,
      into record : Marten::DB::Model,
      strict : Bool = true,
      &block : PatchableSchema::Plan ->
    )
      schema = new(data)
      schema.apply_patch_from(record, strict: strict) { |patch| yield patch }
      schema
    end
  end
end
