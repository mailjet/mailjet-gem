# Changelog

## 2.0.0

A security release with breaking changes. The gem no longer sends your API keys over an unencrypted connection, for REST calls or for SMTP delivery. Some setups that worked with 1.x now raise or fail to deliver, so the major version changes and `~> 1.x` constraints won't pick it up. Read [Upgrading to 2.0.0](README.md#upgrading-to-200) before you update.

### Breaking

- `http://` URLs raise `ArgumentError` ([#291](https://github.com/mailjet/mailjet-gem/pull/291)). Setting `end_point` to an `http://` URL raises at once and keeps the previous value. A `url:` passed to a single call raises only when that call runs, for example inside a background job, and it raises `ArgumentError`, not `Mailjet::ApiError`. Loopback hosts (`localhost`, `127.0.0.1`, `::1`) are still allowed, but other `http://` hosts, such as a mock server at `http://mock:3000` in Docker Compose, now raise. There is no opt-out. This replaces the warning added in 1.10.0.
- SMTP delivery through `Mailjet::Mailer` requires STARTTLS ([#291](https://github.com/mailjet/mailjet-gem/pull/291)). A relay that doesn't offer STARTTLS now fails with `Net::SMTPUnsupportedCommand` instead of logging in unencrypted. If your app sets `raise_delivery_errors = false`, that mail is dropped without an error. To send through such a relay anyway, set `enable_starttls_auto: false` in `mailjet_settings`; the login to that relay is then unencrypted.
- The gem requires `mail` 2.8 or newer, the first version with `enable_starttls` ([#291](https://github.com/mailjet/mailjet-gem/pull/291)).
- The gemspec requires Ruby 2.6 or newer. Faraday 2, which the gem has needed since 1.8.0, already did, so this only makes the requirement visible.
- `Mailjet::Rack::Endpoint` handles only `POST` requests on its path. Other methods, such as a `GET` on the callback path, now reach your app. A `POST` with an empty body gets `400` instead of calling your block with `nil` ([#293](https://github.com/mailjet/mailjet-gem/pull/293)).

### Security

- API keys no longer appear in errors. Since 1.8.0, `Mailjet::CommunicationError#object` (and `Mailjet::BadRequest`, `Mailjet::Unauthorized`) carried the `Authorization` header, so the key and secret ended up in `inspect` output, logs and error trackers. The header now reads `[FILTERED]` ([#292](https://github.com/mailjet/mailjet-gem/pull/292)).
- `Mailjet::Rack::Endpoint` takes optional `username:` and `password:` options. When set, callbacks without matching HTTP Basic credentials get `401` and your block isn't called. See [Check that callbacks come from Mailjet](README.md#check-that-callbacks-come-from-mailjet) ([#293](https://github.com/mailjet/mailjet-gem/pull/293)).
- Action classes such as `Campaigndraft_schedule` and `Template_detailcontent` build their URL per call. They used to write the record ID into shared class state, so under Puma or Sidekiq a call could reach another record's URL ([#295](https://github.com/mailjet/mailjet-gem/pull/295)).

### Added

- `Template_detailcontent` and `Campaigndraft_schedule` allow PUT, so template content and campaign draft schedules can be changed with `update_attributes` ([#294](https://github.com/mailjet/mailjet-gem/pull/294)).

### Fixed

- Every call raised `NoMethodError` when the gem was loaded with `ruby -Ilib` or vendored, because the User-Agent read the version from `Gem.loaded_specs` ([#292](https://github.com/mailjet/mailjet-gem/pull/292)).
- `save` and `update_attributes` on an action-class record go to the URL the record came from, not to the one the class built last ([#295](https://github.com/mailjet/mailjet-gem/pull/295)).
- `find` and `delete` on action classes no longer add the ID twice, as in `/campaigndraft/1/detailcontent/1`, and `Contact_managemanycontacts.find(job_id)` requests `/contact/managemanycontacts/{job_id}` ([#295](https://github.com/mailjet/mailjet-gem/pull/295)).
- `Template_detailcontent` sends the content fields (text part, HTML part, headers, MJML content) instead of the template's own fields, and `mjml_content` is sent as `MJMLContent` for every resource ([#294](https://github.com/mailjet/mailjet-gem/pull/294)).
- `Mailjet::Rack::Endpoint` returns lowercase headers, so it passes `Rack::Lint` on Rack 3 ([#290](https://github.com/mailjet/mailjet-gem/pull/290)).

### Deprecated

- The deprecated classes listed under 1.9.0 are still included, because Mailjet hasn't shut their endpoints down yet. They will be removed in a 2.x release once it does, when they stop working. Their warning no longer names 2.0.0.

### Documentation

- The README has an upgrade guide for 2.0.0, documents the STARTTLS requirement, and drops the `api.us.mailjet.com` base URL, which doesn't resolve.

### Tests

- CI runs Ruby 2.6 to 4.0, plus a job against `mail` 2.8.1. The 7 pending specs now run ([#290](https://github.com/mailjet/mailjet-gem/pull/290)).

## 1.10.0

A security release. The gem now verifies TLS certificates, so a man-in-the-middle can no longer read or change API calls, API keys included. Upgrade if you use any earlier 1.x version.

### Security

- Connections verify the server's TLS certificate. Earlier versions turned verification off ([#284](https://github.com/mailjet/mailjet-gem/pull/284)). If calls fail with a `Mailjet::CommunicationError` that says `certificate verify failed` after upgrading, the host you call does not present a valid certificate for its name.
- A warning is printed once when `end_point`, or a `url:` passed to a call, starts with `http://`, because plain HTTP sends API keys unencrypted ([#286](https://github.com/mailjet/mailjet-gem/pull/286)). Run Ruby with `-W0` to silence it.

### Fixed

- The `read_timeout` and `open_timeout` call options work again. The switch to Faraday in 1.8.0 dropped them without a warning ([#285](https://github.com/mailjet/mailjet-gem/pull/285)). See [Timeouts](README.md#timeouts).
- Creating an `Eventcallbackurl` no longer sets the class's API version to the callback's `Version` field, which sent every later `Eventcallbackurl` call to `/1/REST/...` ([#267](https://github.com/mailjet/mailjet-gem/issues/267), [#288](https://github.com/mailjet/mailjet-gem/pull/288)).

### Documentation

- The Gemfile source, gemspec homepage and README links use https ([#287](https://github.com/mailjet/mailjet-gem/pull/287)).

### Tests

- `rake spec` runs every file matching `spec/**/*_spec.rb`. CI had skipped 7 spec files, 16 examples ([#283](https://github.com/mailjet/mailjet-gem/pull/283)).

## 1.9.0

Mailjet has [deprecated some Email API endpoints](https://dev.mailjet.com/openapi/openapi-mailjet/deprecated-endpoints) and plans to shut them down. This release adds the one replacement the gem was missing and warns on the classes that wrap deprecated endpoints. Those classes will be removed in 2.0.0. See [Deprecated resources](README.md#deprecated-resources) in the README for the code changes.

### Added

- `Mailjet::Statistics_recipient_esp` for `GET /v3/REST/statistics/recipient-esp`, the replacement for `Domainstatistics` ([#276](https://github.com/mailjet/mailjet-gem/pull/276)).
- `from_ts` and `to_ts` filters on `Mailjet::Statcounters`; the `Day` and `Hour` resolutions need them ([#277](https://github.com/mailjet/mailjet-gem/pull/277)).

### Deprecated

These classes print a warning the first time they are used and will be removed in 2.0.0 ([#279](https://github.com/mailjet/mailjet-gem/pull/279)). Run Ruby with `-W0` to silence the warnings.

| Deprecated class | Replacement |
| --- | --- |
| `Newsletter` | `Campaigndraft` |
| `Newsletter_detailcontent` | `Campaigndraft_detailcontent` |
| `Newsletter_schedule` | `Campaigndraft_schedule` |
| `Newsletter_send` | `Campaigndraft_send` |
| `Newsletter_status` | `Campaigndraft_status` |
| `Newsletter_test` | `Campaigndraft_test` |
| `Apikeytotals` | `Statcounters` with `counter_source: "APIKey"` |
| `Campaigngraphstatistics` | `Statcounters` with `counter_source: "Campaign"` |
| `Campaignstatistics` | `Statcounters` with `counter_source: "Campaign"` |
| `Graphstatistics` | `Statcounters` with `counter_resolution: "Day"` or `"Hour"` |
| `Liststatistics` | `Statcounters` with `counter_source: "List"` |
| `Messagestatistics` | `Statcounters` with `counter_timing: "Message"` |
| `Openstatistics` | `Statcounters` with `counter_timing: "Message"` |
| `Senderstatistics` | `Statcounters` with `counter_source: "Sender"` |
| `Domainstatistics` | `Statistics_recipient_esp` |

### Documentation

- README guide for moving off the deprecated resources ([#280](https://github.com/mailjet/mailjet-gem/pull/280)).
- The README's PUT example uses `is_unsubscribed` instead of the legacy `is_active` ([#281](https://github.com/mailjet/mailjet-gem/pull/281)).

### Tests

- Spec for `Campaigndraft_detailcontent.find`, which returns an array, unlike `Newsletter_detailcontent.find` ([#278](https://github.com/mailjet/mailjet-gem/pull/278)).
