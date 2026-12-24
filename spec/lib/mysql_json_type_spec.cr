require "../spec_helper"

private def prepared_json(sql : String, *args) : String?
  Marten::DB::Connection.default.open do |db|
    db.query_one(sql, *args, as: String?)
  end
end

private def unprepared_json(sql : String) : String?
  Marten::DB::Connection.default.open do |db|
    db.unprepared.query_one(sql, as: String?)
  end
end

describe MySql::Type::LigoJson do
  it "reads a JSON value through prepared statements" do
    prepared_json("SELECT JSON_ARRAY(?, ?)", "a", "b").should eq %(["a", "b"])
  end

  it "reads a JSON value through the text protocol" do
    unprepared_json("SELECT JSON_OBJECT('k', 1)").should eq %({"k": 1})
  end

  it "reads a null JSON value as nil" do
    prepared_json("SELECT CAST(NULL AS JSON)").should be_nil
  end

  it "keeps multibyte text intact" do
    text = "café 日本語"
    json = prepared_json("SELECT JSON_ARRAY(?)", text).not_nil!

    Array(String).from_json(json).should eq [text]
  end

  it "reads a document past the three-byte length prefix" do
    text = "x" * 70_000
    json = prepared_json("SELECT JSON_ARRAY(?)", text).not_nil!

    Array(String).from_json(json).first.size.should eq text.size
  end

  it "keeps binding string parameters as strings" do
    MySql::Type.type_for(String).should eq MySql::Type::String
  end
end
