# lib/core/responsive/

**Owner:** A

`isWideLayout(context)` selects the wide layout at 600 dp or wider, or in
landscape orientation. `ResponsiveLayout(phone:, wide:)` switches between
the supplied widgets and keeps both subtrees mounted so transient UI state
survives rotation.
