require "../spec_helper"
require "../support/jsonn/**"

private def table_name : String
  JsonnSpecRecord.db_table
end

private def column_type(column : String) : String
  sql = "SELECT CAST(DATA_TYPE AS CHAR(32)) FROM information_schema.COLUMNS " \
        "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?"
  Marten::DB::Connection.default.open do |db|
    db.query_one(sql, table_name, column, as: String)
  end
end

private def insert_raw(sql : String) : Int64
  Marten::DB::Connection.default.open do |db|
    db.exec(sql).last_insert_id
  end
end

describe Ligo::JsonnField do
  it "creates a native JSON column" do
    column_type("tags").should eq "json"
  end

  it "reads a stored document back as JSON::Any" do
    record = JsonnSpecRecord.create!(document: JSON.parse(%({"a": [1, 2]})))

    JsonnSpecRecord.get!(id: record.id).document.not_nil!["a"].should eq [1, 2]
  end

  it "reads a string list back as a JsonList" do
    record = JsonnSpecRecord.create!(tags: Ligo::JsonList.new(["a", "b"]))

    JsonnSpecRecord.get!(id: record.id).tags.should eq ["a", "b"]
  end

  it "reads an id list back without losing precision" do
    big_id = 9_007_199_254_740_993_i64
    record = JsonnSpecRecord.create!(member_ids: Ligo::JsonList.new([1_i64, big_id]))

    ids = JsonnSpecRecord.get!(id: record.id).member_ids
    ids.should eq [1_i64, big_id]
  end

  it "reads a serializable object back as its class" do
    record = JsonnSpecRecord.create!(profile: JsonnSpecProfile.new("Ana"))

    JsonnSpecRecord.get!(id: record.id).profile.not_nil!.name.should eq "Ana"
  end

  it "stores nil for an empty nullable document" do
    record = JsonnSpecRecord.create!

    JsonnSpecRecord.get!(id: record.id).document.should be_nil
  end

  it "fills the default list on new records" do
    JsonnSpecRecord.new.tags.should eq [] of String
  end

  it "gives each record its own copy of a document default" do
    JsonnSpecRecord.new.settings.not_nil!["flags"].as_a << JSON::Any.new("leaked")

    JsonnSpecRecord.new.settings.not_nil!["flags"].as_a.should be_empty
  end

  it "rejects a default that records could mutate and share" do
    expect_raises(ArgumentError) do
      Ligo::JsonnField.new("profile", default: JsonnSpecProfile.new("Ana"))
    end
  end

  it "keeps id lists usable in in-filters" do
    Ligo::User.filter(id__in: [1_i64, 2_i64]).to_a.should be_empty
  end

  it "applies the column default to inserts that omit the column" do
    id = insert_raw("INSERT INTO #{table_name} () VALUES ()")

    JsonnSpecRecord.get!(id: id).tags.should eq [] of String
  end

  it "keeps quotes and backslashes in column defaults literal" do
    id = insert_raw("INSERT INTO #{table_name} () VALUES ()")

    JsonnSpecRecord.get!(id: id).quoted_tags.should eq ["it's \\ \"x\""]
  end

  it "rejects stored JSON that does not match the typed list" do
    id = insert_raw(%(INSERT INTO #{table_name} (tags) VALUES ('[1, 2]')))

    expect_raises(JSON::ParseException) { JsonnSpecRecord.get!(id: id) }
  end

  it "rejects a non-JSON string at the database" do
    expect_raises(Exception, /Invalid JSON/) do
      insert_raw(%(INSERT INTO #{table_name} (tags) VALUES ('not json')))
    end
  end

  it "refuses to save a document over the size limit" do
    big = "x" * (Ligo::JsonnField::MAX_DOCUMENT_BYTES + 1)
    record = JsonnSpecRecord.new(tags: Ligo::JsonList.new([big]))

    record.save.should be_false
  end

  it "names the size limit in the validation error" do
    big = "x" * (Ligo::JsonnField::MAX_DOCUMENT_BYTES + 1)
    record = JsonnSpecRecord.new(tags: Ligo::JsonList.new([big]))
    record.valid?

    record.errors.first.message.should contain "bytes"
  end

  it "refuses to serialize a document over the size limit" do
    big = "x" * (Ligo::JsonnField::MAX_DOCUMENT_BYTES + 1)
    field = JsonnSpecRecord.get_field("tags")

    expect_raises(ArgumentError) { field.to_db(Ligo::JsonList.new([big])) }
  end

  it "accepts a plain list through the setter" do
    record = JsonnSpecRecord.new
    record.tags = ["a", "b"]

    record.tags.should eq ["a", "b"]
  end

  it "accepts a plain list when creating a record" do
    escaped = "bell \e and quote \""
    record = JsonnSpecRecord.create!(tags: [escaped])

    JsonnSpecRecord.get!(id: record.id).tags.should eq [escaped]
  end

  it "accepts a plain list when updating a record" do
    record = JsonnSpecRecord.create!
    record.update!(tags: ["updated"])

    JsonnSpecRecord.get!(id: record.id).tags.should eq ["updated"]
  end

  it "accepts a plain id list for a typed id field" do
    record = JsonnSpecRecord.create!(member_ids: [3_i64, 4_i64])

    JsonnSpecRecord.get!(id: record.id).member_ids.should eq [3_i64, 4_i64]
  end

  it "accepts a plain list for an untyped document" do
    record = JsonnSpecRecord.create!(document: ["x", "y"])

    JsonnSpecRecord.get!(id: record.id).document.should eq JSON.parse(%(["x", "y"]))
  end
end
