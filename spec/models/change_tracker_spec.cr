require "../spec_helper"

describe ChangeTracker do
  it "records a changelog entry on create, update and delete" do
    user = create_user

    create_log = Ligo::Changelog.filter(
      record_class: "Ligo::User",
      record_id: user.id,
      action_type: Ligo::Changelog::ActionType::CREATE
    ).first
    create_log.should_not be_nil

    user.first_name = "Renamed"
    user.save!

    update_log = Ligo::Changelog.filter(
      record_class: "Ligo::User",
      record_id: user.id,
      action_type: Ligo::Changelog::ActionType::UPDATE
    ).first
    update_log.should_not be_nil
    update_log.not_nil!.changes.to_s.should contain "first_name"

    user_id = user.id
    user.delete

    delete_log = Ligo::Changelog.filter(
      record_class: "Ligo::User",
      record_id: user_id,
      action_type: Ligo::Changelog::ActionType::DELETE
    ).first
    delete_log.should_not be_nil
  end

  it "records the performer id from Current on the changelog entry" do
    performer = create_user
    Current.set_performer_id(performer.id)

    tracked = create_user

    log = Ligo::Changelog.filter(
      record_class: "Ligo::User",
      record_id: tracked.id,
      action_type: Ligo::Changelog::ActionType::CREATE
    ).first.not_nil!

    log.performer_id.should eq performer.id
  ensure
    Current.clear
  end
  it "records the changelog tag from Current on the changelog entry" do
    Current.set_tag("school:42")
    tracked = create_user

    log = Ligo::Changelog.filter(
      record_class: "Ligo::User",
      record_id: tracked.id,
      action_type: Ligo::Changelog::ActionType::CREATE
    ).first.not_nil!

    log.tag.should eq "school:42"
  ensure
    Current.clear
  end
  it "omits sensitive authentication fields from changes" do
    user = create_user
    user.generate_password_reset_token
    user.generate_email_verification_token!
    user.save!

    log = Ligo::Changelog.filter(
      record_class: "Ligo::User",
      record_id: user.id,
      action_type: Ligo::Changelog::ActionType::UPDATE
    ).first.not_nil!

    changes = log.changes.to_s
    changes.should_not contain "reset_password_token"
    changes.should_not contain "email_verification_token"
  end
end
