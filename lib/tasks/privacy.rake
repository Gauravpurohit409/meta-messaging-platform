namespace :privacy do
  desc "Delete one phone number from a desk, keeping an opt-out hash when they had opted out"
  task :erase_phone, [ :user_id, :phone ] => :environment do |_task, args|
    user = User.find(args[:user_id])
    Privacy::ErasePhone.call(user: user, phone_number: args[:phone])
    puts "Erased #{PhoneNumbers.normalize(args[:phone])} for user #{user.id}"
  end
end
