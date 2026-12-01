# Storefront visual system

The Edit uses warm paper, forest green, muted sage and restrained borders. The
retail pages use editorial photography and larger display type; account and
workspace screens share the same surfaces, inputs and actions.

`app/lib/design/store_design.dart` owns the palette, Material theme, page
introductions, responsive navigation and product hover treatment. Customer
accounts and the integration workspace use a left navigation card on desktop
and a labelled section selector on smaller screens. Account navigation stays visible while desktop histories scroll. The desktop
workspace navigation scrolls independently so every tool remains reachable.

DM Sans and DM Serif Display are bundled from the Google Fonts repository under
their included OFL licenses in `app/assets/fonts/`. Font loading does not depend
on a third-party runtime CDN. Product images continue to use their API URLs.

The catalogue has a bounded desktop canvas, responsive benefits, an image-led
introduction, clear product cards and working footer destinations. Product detail
uses a consistent gallery surface and selected-thumbnail borders. Basket and
checkout have clear page introductions. Shared loading, empty, error and busy
states use the same visual language as the rest of the storefront.

Keep primary actions visually dominant, avoid adding nonfunctional promotional
controls, and retain API-connected behaviour when changing presentation.
