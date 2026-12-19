module ApplicationHelper
  def app_name
    name = Meta::AppConfig.display_name
    name == "Marquee" ? "Poster" : name
  end

  def app_support_email
    ENV["SUPPORT_EMAIL"].presence || "mrigank.nehra@novacapitaaldxb.com"
  end

  def field_class
    "mt-1 w-full rounded-lg border border-[#d7e0db] bg-white px-3 py-2.5 text-[15px] text-[#1b2420] outline-none ring-[#128c4a] placeholder:text-[#8b9891] focus:ring-2"
  end

  def label_class
    "block text-sm font-medium text-[#2c3832]"
  end

  def btn_primary
    "inline-flex items-center justify-center rounded-lg bg-[#128c4a] px-4 py-2.5 text-sm font-semibold text-white transition hover:bg-[#0e733c] disabled:opacity-60"
  end

  def btn_secondary
    "inline-flex items-center justify-center rounded-lg bg-white px-4 py-2.5 text-sm font-semibold text-[#1b2420] ring-1 ring-[#d7e0db] transition hover:bg-[#f4f8f5]"
  end

  def btn_danger
    "inline-flex items-center justify-center rounded-lg bg-white px-4 py-2.5 text-sm font-semibold text-[#9f2d2d] ring-1 ring-[#f0c9c2] transition hover:bg-[#fff5f2]"
  end

  def nav_class(path)
    nav_item_class(nav_active?(path))
  end

  def nav_item_class(active)
    base = "flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium"
    if active
      "#{base} bg-[#e7f6ee] text-[#0e733c]"
    else
      "#{base} text-[#3d4a44] hover:bg-[#f3f6f4]"
    end
  end

  def nav_active?(path)
    if path == dashboard_path
      request.path == dashboard_path
    elsif path == inbox_path
      request.path == inbox_path && params[:view] != "contacts"
    elsif path == contacts_inbox_path
      request.path == inbox_path && params[:view] == "contacts"
    else
      request.path == path || request.path.start_with?("#{path}/")
    end
  end

  def contacts_inbox_path
    inbox_path(view: "contacts")
  end

  def nav_icon(name)
    paths = {
      dashboard: "M4 4h7v7H4V4zm9 0h7v4h-7V4zM4 13h7v7H4v-7zm9-3h7v10h-7V10z",
      chat: "M5 5h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H9l-4 3v-3H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2z",
      campaigns: "M4 6h16v2H4V6zm0 5h16v2H4v-2zm0 5h10v2H4v-2z",
      contacts: "M8 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zm8 0a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM3 19c0-2.8 2.2-5 5-5s5 2.2 5 5H3zm10 0c0-1.5.6-2.9 1.6-3.9A5 5 0 0 1 21 19h-8z",
      templates: "M6 4h9l5 5v11a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2zm8 1.5V10h4.5",
      connection: "M12 8.5A3.5 3.5 0 1 0 12 15.5 3.5 3.5 0 0 0 12 8.5zM4 12h2m12 0h2M12 4v2m0 12v2"
    }
    tag.svg(viewBox: "0 0 24 24", class: "h-4 w-4 shrink-0", fill: "none", stroke: "currentColor", "stroke-width": "1.8", "aria-hidden": true) do
      tag.path(d: paths.fetch(name), "stroke-linecap": "round", "stroke-linejoin": "round")
    end
  end

  def workspace_contacts
    consents = current_user.consents.order(consented_at: :desc).to_a
    inbound_numbers = current_user.inbound_messages.distinct.pluck(:from_number)
    recipient_numbers = CampaignRecipient.joins(:campaign).where(campaigns: { user_id: current_user.id }).distinct.pluck(:phone_number)

    known = consents.map(&:phone_number)
    extras = (inbound_numbers + recipient_numbers).uniq - known

    { consents: consents, extras: extras.sort }
  end

  def status_pill(status)
    palette = {
      "draft" => "bg-[#eef2f0] text-[#4d5b54]",
      "pending" => "bg-[#fff4d8] text-[#8a5a10]",
      "approved" => "bg-[#e5f6ec] text-[#0f7a3e]",
      "rejected" => "bg-[#fde8e4] text-[#9f2d2d]",
      "paused" => "bg-[#fff4d8] text-[#8a5a10]",
      "disabled" => "bg-[#fde8e4] text-[#9f2d2d]",
      "flagged" => "bg-[#fff4d8] text-[#8a5a10]",
      "archived" => "bg-[#eef2f0] text-[#4d5b54]",
      "running" => "bg-[#e7f6ee] text-[#0e733c]",
      "scheduled" => "bg-[#fff4d8] text-[#8a5a10]",
      "completed" => "bg-[#e5f6ec] text-[#0f7a3e]",
      "failed" => "bg-[#fde8e4] text-[#9f2d2d]",
      "sent" => "bg-[#e7eef8] text-[#1e3a5f]",
      "delivered" => "bg-[#e5f6ec] text-[#0f7a3e]",
      "read" => "bg-[#dcf5e6] text-[#0b5f32]",
      "queued" => "bg-[#eef2f0] text-[#4d5b54]",
      "pending_recipient" => "bg-[#eef2f0] text-[#4d5b54]"
    }
    classes = palette.fetch(status.to_s, "bg-[#eef2f0] text-[#4d5b54]")
    tag.span(status.to_s.humanize, class: "inline-flex items-center rounded-full px-2.5 py-1 text-xs font-medium #{classes}")
  end

  def stamp(time)
    return "—" if time.blank?

    zone = time.in_time_zone.strftime("%Z")
    "#{time.in_time_zone.strftime("%-d %b %Y, %-I:%M %p")} #{zone}"
  end

  def greeting
    hour = Time.zone.now.hour
    if hour < 12
      "Good morning"
    elsif hour < 17
      "Good afternoon"
    else
      "Good evening"
    end
  end

  def fill_variables(text, examples, prefix)
    text.to_s.gsub(/\{\{(\d+)\}\}/) do
      examples["#{prefix}_#{$1}"].presence || "{{#{$1}}}"
    end
  end

  def header_media_for(format, attachment, link)
    return if format.blank?

    if link.present?
      { format: format, src: link, filename: File.basename(URI.parse(link).path.to_s) }
    elsif attachment.attached? && attachment.blob.persisted?
      { format: format, src: rails_storage_proxy_path(attachment), filename: attachment.filename.to_s }
    else
      { format: format, src: nil, filename: nil }
    end
  rescue URI::InvalidURIError
    { format: format, src: nil, filename: nil }
  end
end
