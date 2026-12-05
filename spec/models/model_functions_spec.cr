require "../spec_helper"

describe Ligo::ModelFunctions do
  it "returns an integer primary key" do
    organization = Ligo::Organization.new
    organization.id = 42_i64

    organization.id!.should eq 42_i64
  end

  it "returns a string primary key" do
    realm = Ligo::Realm.new
    realm.id = "realm-id"

    realm.id!.should eq "realm-id"
  end

  it "raises when the primary key is not set" do
    expect_raises(NilAssertionError) do
      Ligo::Organization.new.id!
    end
  end

  it "is available on Ligo::User even though it does not inherit Ligo::Model" do
    user = Ligo::User.new
    user.id = 7_i64

    user.id!.should eq 7_i64
  end
end
