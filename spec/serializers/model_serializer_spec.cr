require "../spec_helper"

class NilTestSerializer < ModelSerializer
  protected def fields
    {ok: true}
  end
end

describe ModelSerializer do
  it "returns nil when soft-serializing a nil record" do
    NilTestSerializer.soft_serialize(nil).should be_nil
  end
end
