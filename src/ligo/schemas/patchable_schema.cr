module Ligo
  # Adds merge-patch behavior to schemas.
  #
  # A patchable schema validates the request payload like any other schema, then
  # builds an atomic patch plan for a model record. A field is only touched when
  # its key is present in the raw request data:
  #
  # - an absent key leaves the current value unchanged;
  # - an explicit `null` clears the value;
  # - every other value replaces the current value.
  #
  # Direct scalar schema fields are inferred from the model's field metadata. The
  # optional block handles relations, collections, pseudo-fields, and any field
  # that needs custom resolution:
  #
  # ```
  # schema = CourseSchema.apply(request.data, into: course) do |patch|
  #   patch.assign :program, program, key: "program_id"
  # end
  #
  # return respond_validation_errors(schema) unless schema.errors.empty?
  # ```
  #
  # Validation failures and patch failures are returned on the schema, and no
  # assignment is applied when either kind of failure exists.
  module PatchableSchema
    # A collected set of field assignments for a single patch request.
    class Plan
      # Returns the field assignment calls keyed by model field ID.
      getter assignments = {} of String => Proc(Marten::DB::Model, String, Nil)

      # Returns the raw request keys that were handled explicitly.
      getter handled_keys = Set(String).new

      # Returns the patch errors as `{field_id, message}` tuples.
      #
      # A `nil` field ID represents a global error.
      getter errors = [] of {String?, String}

      # Assigns a value to a model field.
      #
      # The optional `key` identifies the raw request key that was consumed by
      # this assignment. It defaults to the field name.
      def assign(
        field : String | Symbol,
        value,
        *,
        key : String | Symbol | Nil = nil,
      ) : Nil
        id = field.to_s
        @assignments[id] = ->(record : Marten::DB::Model, target_id : String) { record.set_field_value(target_id, value) }
        @handled_keys << (key || id).to_s
      end

      # Marks a raw request key as intentionally handled without assigning it.
      def consume(key : String | Symbol) : Nil
        @handled_keys << key.to_s
      end

      # Registers a patch error.
      def error(message : String, field : String | Symbol | Nil = nil) : Nil
        @errors << {field.try(&.to_s), message}
      end
    end

    # Returns the schema after applying the patch, or after recording why it could
    # not be applied.
    #
    # The schema is validated first. If validation fails, the record is not
    # touched and the schema is returned with its validation errors. If strict
    # mode is enabled, unknown raw keys and known fields that were not handled
    # explicitly also prevent the record from being touched.
    def apply_patch_from(record : Marten::DB::Model, strict : Bool = true) : self
      apply_patch_from(record, strict: strict) { |_plan| }
    end

    # :ditto:
    def apply_patch_from(
      record : Marten::DB::Model,
      strict : Bool = true,
      &block : Plan ->
    ) : self
      return self unless valid?

      plan = build_patch_plan(record, strict) { |patch| yield patch }
      add_plan_errors(plan)

      return self unless plan.errors.empty?

      apply_plan(record, plan)
      self
    end

    private def build_patch_plan(
      record : Marten::DB::Model,
      strict : Bool,
      &block : Plan ->
    ) : Plan
      plan = Plan.new
      fields = self.class.fields
      skipped = self.class.skipped_fields

      fields.each do |field|
        id = field.id
        next unless data.has_key?(id)

        if skipped.includes?(id)
          plan.consume(id)
          next
        end

        model_field = record.class.fields.find { |candidate| candidate.id == id }
        next if model_field.nil?
        next if model_field.relation?
        next if model_field.primary_key?

        if raw_null?(id)
          plan.assign(id, nil, key: id)
        else
          value = validated_data[id]?
          next if value.is_a?(Marten::HTTP::UploadedFile)
          next if value.is_a?(Array)

          plan.assign(id, value, key: id)
        end
      end

      yield plan

      if strict
        raw_keys.each do |key|
          next if fields.any? { |field| field.id == key }
          next if skipped.includes?(key)
          next if plan.handled_keys.includes?(key)

          plan.error("Unknown field '#{key}'", key)
        end

        fields.each do |field|
          id = field.id
          next unless data.has_key?(id)
          next if skipped.includes?(id)
          next if plan.handled_keys.includes?(id)

          plan.error("Field '#{id}' must be assigned explicitly", id)
        end
      end

      plan.assignments.each_key do |id|
        next unless resolve_model_field(record, id).nil?

        plan.error("Unknown field '#{id}'", id)
      end

      plan
    end

    private def add_plan_errors(plan : Plan) : Nil
      plan.errors.each do |field, message|
        if field.nil?
          errors.add(message)
        else
          errors.add(field, message)
        end
      end
    end

    private def apply_plan(record : Marten::DB::Model, plan : Plan) : Nil
      applied = [] of Proc(Nil)

      plan.assignments.each do |field_id, assignment|
        model_field = resolve_model_field(record, field_id)
        next if model_field.nil?

        target_id = model_field.relation? ? model_field.relation_name : model_field.id
        if model_field.relation?
          previous = record.get_related_object_variable(target_id)
        else
          previous = record.get_field_value(target_id)
        end

        begin
          assignment.call(record, target_id)
          applied << -> { record.set_field_value(target_id, previous) }
        rescue ex : Marten::DB::Errors::UnexpectedFieldValue | Marten::DB::Errors::UnknownField
          applied.reverse_each do |rollback|
            begin
              rollback.call
            rescue
            end
          end

          errors.add(field_id, "Cannot apply value: #{ex.message}")
          return
        end
      end
    end

    private def resolve_model_field(
      record : Marten::DB::Model,
      field_id : String,
    ) : Marten::DB::Field::Base?
      record.class.fields.find do |field|
        field.id == field_id || (field.relation? && field.relation_name == field_id)
      end
    end

    private def raw_keys : Array(String)
      keys = [] of String
      data.each { |key, _value| keys << key.to_s }
      keys
    end

    private def raw_null?(field_id : String) : Bool
      value = data[field_id]?
      value.nil? || (value.is_a?(::JSON::Any) && value.raw.nil?)
    end
  end
end
