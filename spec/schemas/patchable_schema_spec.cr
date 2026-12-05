require "../spec_helper"

class PatchableSchemaSpecOrganization < Ligo::Model
  field :id, :big_int, primary_key: true, auto: true
  field :name, :string, max_size: 255, null: false, blank: false
end

class PatchableSchemaSpecModel < Ligo::Model
  field :id, :big_int, primary_key: true, auto: true
  field :name, :string, max_size: 255, null: true, blank: true
  field :count, :int, null: true, blank: true
  field :active, :bool, null: true, blank: true
  field :secret, :string, max_size: 255, null: true, blank: true
  field :organization, :many_to_one, to: PatchableSchemaSpecOrganization, null: true, blank: true
end

class PatchableSchemaSpecSchema < Ligo::Schema
  field :name, :string, required: false
  field :count, :int, required: false
  field :active, :bool, required: false
  field :secret, :string, required: false
  field :organization_id, :int, required: false

  skip :secret
end

class PatchableSchemaRequiredSpecSchema < Ligo::Schema
  field :name, :string
end

private def patch_data(**values) : Marten::Schema::DataHash
  data = Marten::Schema::DataHash.new
  values.each { |key, value| data[key.to_s] = value }
  data
end

describe Ligo::PatchableSchema do
  it "applies direct scalar fields that are present" do
    record = PatchableSchemaSpecModel.new
    record.name = "old"

    schema = PatchableSchemaSpecSchema.apply(
      patch_data(name: "new", count: 3_i64, active: true),
      into: record
    )

    schema.errors.empty?.should be_true
    record.name.should eq "new"
    record.count.should eq 3
    record.active.should be_true
  end

  it "leaves fields absent from the payload unchanged" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"
    record.count = 1

    schema = PatchableSchemaSpecSchema.apply(patch_data(count: 2_i64), into: record)

    schema.errors.empty?.should be_true
    record.name.should eq "keep"
    record.count.should eq 2
  end

  it "clears a value when the key is explicitly null" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"
    record.count = 1

    schema = PatchableSchemaSpecSchema.apply(patch_data(name: nil, count: nil), into: record)

    schema.errors.empty?.should be_true
    record.name.should be_nil
    record.count.should be_nil
  end

  it "stores an empty string as a concrete replacement value" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"

    schema = PatchableSchemaSpecSchema.apply(patch_data(name: ""), into: record)

    schema.errors.empty?.should be_true
    record.name.should eq ""
  end

  it "uses a block to assign relations and consumes the source key" do
    record = PatchableSchemaSpecModel.new
    organization = PatchableSchemaSpecOrganization.new
    organization.name = "Acme"

    schema = PatchableSchemaSpecSchema.apply(
      patch_data(organization_id: 1_i64),
      into: record
    ) do |patch|
      patch.assign :organization, organization, key: "organization_id"
    end

    schema.errors.empty?.should be_true
    record.organization.should be organization
  end

  it "reports a relation field as unhandled when no block consumes it" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"

    schema = PatchableSchemaSpecSchema.apply(patch_data(organization_id: 1_i64), into: record)

    schema.errors.empty?.should be_false
    schema.errors["organization_id"].size.should eq 1
    record.name.should eq "keep"
  end

  it "does not auto-apply skipped fields but still accepts them in strict mode" do
    record = PatchableSchemaSpecModel.new
    record.secret = "keep"

    schema = PatchableSchemaSpecSchema.apply(patch_data(secret: "new"), into: record)

    schema.errors.empty?.should be_true
    record.secret.should eq "keep"
    PatchableSchemaSpecSchema.skipped_fields.should contain "secret"
  end

  it "lets a block assign a skipped field explicitly" do
    record = PatchableSchemaSpecModel.new
    record.secret = "old"

    schema = PatchableSchemaSpecSchema.apply(patch_data(secret: "new"), into: record) do |patch|
      patch.assign :secret, "new"
    end

    schema.errors.empty?.should be_true
    record.secret.should eq "new"
  end

  it "lets a block override an inferred value" do
    record = PatchableSchemaSpecModel.new

    schema = PatchableSchemaSpecSchema.apply(patch_data(name: "inferred"), into: record) do |patch|
      patch.assign :name, "overridden"
    end

    schema.errors.empty?.should be_true
    record.name.should eq "overridden"
  end

  it "rejects unknown keys in strict mode without mutating the record" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"

    schema = PatchableSchemaSpecSchema.apply(patch_data(name: "new", unknown: "x"), into: record)

    schema.errors.empty?.should be_false
    schema.errors["unknown"].size.should eq 1
    record.name.should eq "keep"
  end

  it "ignores unhandled schema fields in non-strict mode" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"

    schema = PatchableSchemaSpecSchema.apply(
      patch_data(name: "new", organization_id: 1_i64),
      into: record,
      strict: false
    )

    schema.errors.empty?.should be_true
    record.name.should eq "new"
  end

  it "clears a JSON null received through request parameters" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"

    data = Marten::HTTP::Params::Data.new
    values = Array(Marten::HTTP::Params::Data::Value).new
    values << JSON::Any.new(nil)
    data["name"] = values

    schema = PatchableSchemaSpecSchema.apply(data, into: record)

    schema.errors.empty?.should be_true
    record.name.should be_nil
  end

  it "ignores unknown keys in non-strict mode" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"

    schema = PatchableSchemaSpecSchema.apply(
      patch_data(name: "new", unknown: "x"),
      into: record,
      strict: false
    )

    schema.errors.empty?.should be_true
    record.name.should eq "new"
  end

  it "does not apply anything when schema validation fails" do
    record = PatchableSchemaSpecModel.new
    record.name = "keep"

    schema = PatchableSchemaRequiredSpecSchema.apply(patch_data, into: record)

    schema.errors.empty?.should be_false
    record.name.should eq "keep"
  end

  it "returns the schema instance through the class entry point" do
    record = PatchableSchemaSpecModel.new

    schema = PatchableSchemaSpecSchema.apply(patch_data(name: "new"), into: record)

    schema.should be_a(PatchableSchemaSpecSchema)
  end
end
