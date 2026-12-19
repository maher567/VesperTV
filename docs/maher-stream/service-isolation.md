# Fork service isolation — release blocker

Inspected at 3e30b43c23a35c261b86673548aaa4a70b5343b3. This is a read-only inventory, not a claim of remediation.

| Component | Verified reference | Required action |
| --- | --- | --- |
| Update feed | [app_update_service.dart](../../lib/services/app_update_service.dart): _repoApi = https://api.github.com/repos/NoXqc/VesperTV | Configure fork-owned release feed; reject unapproved download origins and test signing/installer behavior before enabling updates. |
| Phone pairing | [phone_pairing_service.dart](../../lib/services/phone_pairing_service.dart): VESPER_PAIR_RELAY defaults to https://pair.vespertv.app | Provision an independent relay; fail closed for remote pairing without configuration. Review all consumers of the setting and app headers. |
| Android update channel | app_update_service.dart: com.nox.nox_iptv/app_update | Coordinate with native channel implementation when rebranding; do not change Dart alone. |

Do not distribute a modified build under the upstream branding or use the upstream pairing relay. Preserve attribution, GPL obligations, and original source notices. No new endpoints or secrets have been provisioned in this pass. CI must be enabled only after inspecting publishing/integration workflows; verify actual test and build results before merging.

Next: inventory native IDs, app icons, update/feed callers, remote transfer clients and third-party service terms. Use authorized media only.
