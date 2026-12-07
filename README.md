# Marquee

Marquee is a WhatsApp campaign desk. You draft a message template, submit it to Meta for review, and — once it is approved — send it to customers who opted in.

It is a Rails monolith: Hotwire for the desk, PostgreSQL for the records, Sidekiq and Redis for the sends, and the WhatsApp Cloud API for the live calls. The product notes from the research sit in [WHATSAPP_CAMPAIGN_PLATFORM_RD.md](WHATSAPP_CAMPAIGN_PLATFORM_RD.md).

## What you can do

- Draft a template with a header, body, footer, and up to three buttons, and watch a phone preview while you type.
- Choose a template type: text, image, video, or document. Media types add a sample header file (an upload or a public link) and the preview shows it above the body. Location, carousel, and limited time offer are shown but not available yet. The type list follows the category, per Meta's rules (`TemplateTypeRules`): authentication templates are text only with no header or media, utility allows text, image, video, document, and location, and marketing also allows carousel and limited time offer.
- Submit it for review. In demo mode the decision comes back in a few seconds. In live mode Meta reviews it and the status webhook updates the desk.
- Build a campaign from an approved template, a shared set of variable values, and a list of phone numbers or a CSV. Campaigns for image, video, and document templates need the media to send, as an upload or a public link. Images must be PNG or JPEG up to 5MB, videos MP4 or 3GP up to 16MB, documents PDF up to 100MB.
- Launch now or schedule it. Sidekiq sends one message at a time, under the Cloud API throughput, and the campaign page updates as delivery receipts arrive.

## Demo mode

A new desk starts in demo mode, so you can use the product before a Meta app exists.

- Submitting a template sets it to pending, then approves it about three seconds later.
- If the body mentions “legal action”, “scam”, or “you have won”, or the template name contains `reject`, the demo review rejects it.
- Numbers ending in `0000` fail delivery. Every other number is marked delivered a couple of seconds after send.
- Nothing is sent to WhatsApp while demo mode is on.

Turn demo mode off under Connection once you have a WhatsApp Business account id, a phone number id, and a system user token. The token needs `whatsapp_business_messaging` and `whatsapp_business_management`.

## Run it

You need Ruby 3.2, PostgreSQL, and Redis.

```bash
bundle install
bin/rails db:prepare db:seed
bin/dev
```

`bin/dev` starts the web server on port **47291**, the Tailwind watcher, and a Sidekiq worker. Open [http://127.0.0.1:47291](http://127.0.0.1:47291).

Sign in to the seeded desk:

- Email: `demo@marquee.test`
- Password: `password123`

After you seed the database, Evening restock ping is a draft. Open it and launch it to watch demo delivery, including one failed number.

PostgreSQL and Redis have to be running. On this machine:

```bash
sudo pg_ctlcluster 16 main start
redis-server --daemonize yes
```

## Connect Meta for real

1. Create a Meta app with the WhatsApp use case and finish business verification.
2. Create a Facebook Login for Business configuration for Embedded Signup. Set `META_APP_ID`, `META_APP_SECRET`, and `META_EMBEDDED_SIGNUP_CONFIG_ID`.
3. In the Meta app, set the webhook callback to `https://your-host/webhooks/meta` and set the verify token to the same value as `META_VERIFY_TOKEN`.
4. Subscribe to `message_template_status_update`, `messages`, and `account_update`.
5. A business opens Connection and chooses Connect with Meta. Embedded Signup returns a code, and Marquee exchanges it, subscribes to the WhatsApp account, and registers the phone number.

Demo mode can still store a token for rehearsal. It does not call Meta.

The Connection page shows whether the desk is connected. A connected desk lists the WhatsApp Business account id, phone number id, the number customers see, the business name, and whether the webhook subscription is in place, and it offers Disconnect instead of Connect. A desk that is not connected offers Connect with Meta. If Meta refuses a step (the code exchange, the webhook subscription, or the phone number registration), the page stays on Connect and names the step and Meta's reason.

### Template submission errors

Submitting a template for review calls Meta straight away. When Meta accepts it the template is pending the moment the page reloads. When Meta refuses it the template stays a draft and the template page keeps showing Meta's reason, error code, subcode, and trace id until the next successful submission. An expired token asks you to reconnect.

### Uploaded media

Template samples and campaign media can be uploaded and are stored with Active Storage. On Render the web service keeps them on a persistent disk (`ACTIVE_STORAGE_ROOT`). Meta downloads uploaded campaign media from the web service, so set `APP_HOST` to its public hostname on both the web service and the worker (the web service falls back to `RENDER_EXTERNAL_HOSTNAME`). When a template is submitted live, the sample is sent to Meta's resumable upload API, which needs `META_APP_ID`.

Template sends go to `POST /{phone-number-id}/messages` on Graph `v26.0`. Marketing-only features of the Marketing Messages API are not wired up yet.

## Tests

```bash
bundle exec rspec
```

## Deploy on Render

`render.yaml` is a Render Blueprint. In the [Render dashboard](https://dashboard.render.com), choose **New → Blueprint**, connect this repository, and apply it. Render creates:

| Resource | Plan | Role |
| --- | --- | --- |
| `meta-messaging-db` | Basic Postgres | App database. Stays up so desks are not wiped after 30 days. |
| `meta-messaging-redis` | Starter | Sidekiq and Action Cable. Keeps queued sends across restarts. |
| `meta-messaging-platform` | Starter | Puma. Stays awake so Meta can deliver webhooks. |
| `meta-messaging-worker` | Starter | Sidekiq. Sends campaigns and processes webhooks. |
| `meta-messaging-retention` | Starter | Daily purge of old webhook events and old recipients. |

Sidekiq reads `SIDEKIQ_CONCURRENCY` (default 5) and the database pool is sized to the larger of that and `RAILS_MAX_THREADS`, so every worker thread has a connection. The worker polls the scheduled set every second or so, which keeps the "three seconds" demo review close to three seconds.

The first deploy migrates and seeds the demo desk (`demo@marquee.test` / `password123`). The health check is `/up`.

`bundle install` prints a Tailwind note that says to pin `tailwindcss-rails` to `~> 3.3.1`. Ignore that note. This app is already on Tailwind v4, and that pin would break the stylesheet.

You do not need a shell or a local machine to set `SECRET_KEY_BASE`. A blank value makes Rails abort the build. The app fills one in when the variable is missing. Sign-in cookies reset if the service restarts before you set your own. To keep them stable, open the web service in the Render dashboard, go to **Environment**, and set `SECRET_KEY_BASE` to any long random string. The free plan has no shell, and this field does not need one.

After the services are up, open the web service URL, sign in, and use Connection when you want live WhatsApp sends. Add `META_APP_SECRET` on the web service before Meta starts posting webhooks. Webhook URL: `https://<your-service>.onrender.com/webhooks/meta`.

The blueprint generates the Active Record encryption keys on the web service and copies them to the worker. Leave those in place after a WhatsApp token has been saved. `SECRET_KEY_BASE` can stay blank; the app supplies one when Render does not.

`SUPPORT_EMAIL` defaults to mrigank.nehra@novacapitaaldxb.com. That address is who a business emails to ask for deletion. Set `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, and `SMTP_PASSWORD` before you require email confirmation. Until `SMTP_ADDRESS` is set, production lets a new desk sign in without a confirmation email and logs a warning at boot. `RETENTION_WEBHOOK_DAYS` defaults to 30 and covers webhook events and inbound replies. `RETENTION_RECIPIENT_DAYS` defaults to 180. Marketing campaigns saved before opt-in tracking have no consent rows, so they need a new opt-in before they can launch.


### If jobs seem stuck on Render

Template reviews in demo mode, campaign sends, delivery receipts, and webhook processing all run on the `meta-messaging-worker` service. Open it in the Render dashboard and check that it is **Live** and that its logs show `Sidekiq ... starting` followed by jobs being processed. A worker that is redeploying, crash looping, or suspended leaves everything it should run waiting in Redis. The web service and the worker must show the same `REDIS_URL` and `DATABASE_URL` (the blueprint wires both to the same key-value store and database), and the worker needs `APP_HOST` set to the web service's public hostname when campaigns send media.
