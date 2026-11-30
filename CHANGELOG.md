# Changelog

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
