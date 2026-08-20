# Per-identity broker auth from v1, even though provisioning is manual

v1 ships as a headless feed (broker + archive) with no self-serve signup or dashboard — access is manually provisioned. To avoid an auth rewrite when self-serve API-key issuance ships later, v1 issues a distinct identity per consumer (rather than one shared secret, as the prototype does), and archive access is served via a token/link mechanism rather than an ad hoc file handoff. Going self-serve later becomes "automate the issuance," not "redesign the auth model."
