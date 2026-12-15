from decimal import Decimal

from django.contrib.auth import get_user_model
from django.contrib.auth.models import AbstractBaseUser
from django.core.files.base import ContentFile
from django.core.files.storage import default_storage
from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from apps.audit.models import AuditEntry
from apps.club.models import (
    Club,
    ClubLevel,
    CountedOccurrence,
    Membership,
    Mission,
    MissionProgress,
    XpAward,
)
from apps.cms.models import (
    Field as CmsField,
)
from apps.cms.models import (
    Menu as CmsMenu,
)
from apps.cms.models import (
    MenuItem as CmsMenuItem,
)
from apps.cms.models import (
    Page as CmsPage,
)
from apps.cms.models import (
    Section as CmsSection,
)
from apps.cms.models import (
    SectionPlacement as CmsSectionPlacement,
)
from apps.cms.models import (
    SiteEvent as CmsSiteEvent,
)
from apps.cms.models import (
    SiteSettings as CmsSiteSettings,
)
from apps.files.models import StoredFile
from apps.flags.models import Flag, FlagOverride
from apps.notifications.models import Notification, NotificationReceipt
from apps.shop.models import (
    Address,
    Brand,
    Cart,
    CartItem,
    Category,
    CategoryAttribute,
    Collection,
    CollectionItem,
    Coupon,
    Discount,
    DiscountKind,
    InventoryReservation,
    Invoice,
    Order,
    OrderEvent,
    OrderItem,
    Payment,
    Product,
    ProductAttribute,
    ProductImage,
    ProductLike,
    ProductOffer,
    ProductStatus,
    ProductVariant,
    Review,
    Seller,
    ShippingMethod,
    Tag,
)
from apps.support.models import (
    Attachment as SupportAttachment,
)
from apps.support.models import (
    CannedReply,
)
from apps.support.models import (
    Category as SupportCategory,
)
from apps.support.models import (
    Message as SupportMessage,
)
from apps.support.models import (
    Participant as SupportParticipant,
)
from apps.support.models import (
    Tag as SupportTag,
)
from apps.support.models import (
    Ticket as SupportTicket,
)
from apps.support.models import (
    Upload as SupportUpload,
)
from apps.wallet.catalog import (
    ExchangeRate,
    MethodCurrency,
    MethodFee,
    MethodNetwork,
    PaymentMethod,
)
from apps.wallet.models import Wallet, WalletCharge, WalletEntry
from apps.webhooks.models import Delivery as WebhookDelivery
from apps.webhooks.models import Endpoint as WebhookEndpoint
from infrastructure.auth.core.models import PhoneNumber


class Command(BaseCommand):
    help = "Create a complete, repeatable dataset for every enabled demo app."

    @transaction.atomic
    def handle(self, *args: object, **options: object) -> None:
        User = get_user_model()
        shopper, created = User.objects.get_or_create(
            username="shopper@example.test",
            defaults={"email": "shopper@example.test"},
        )
        shopper.email = "shopper@example.test"
        shopper.set_password("demo-pass-123")
        shopper.save()
        Address.objects.update_or_create(
            user=shopper,
            full_name="Demo Shopper",
            defaults={
                "phone": "+10000000000",
                "country": "US",
                "city": "New York",
                "postal_code": "10001",
                "line1": "100 Demo Avenue",
                "is_default": True,
            },
        )

        categories = {
            slug: Category.objects.update_or_create(
                slug=slug,
                defaults={"name": name, "description": description, "icon": icon, "order": order},
            )[0]
            for slug, name, description, icon, order in [
                ("electronics", "Electronics", "Thoughtful tech for everyday life.", "devices", 0),
                ("fashion", "Fashion", "Reliable pieces for daily wear.", "style", 1),
                ("home", "Home & Living", "Small upgrades for a calmer home.", "home", 2),
            ]
        }
        brands = {
            slug: Brand.objects.update_or_create(
                slug=slug,
                defaults={"name": name, "description": f"{name} studio collection."},
            )[0]
            for slug, name in [
                ("northstar", "Northstar"),
                ("morrow", "Morrow"),
                ("forma", "Forma"),
                ("hearth", "Hearth & Home"),
            ]
        }
        sellers = {
            slug: Seller.objects.update_or_create(
                slug=slug,
                defaults={"name": name, "description": description, "city": "Tehran"},
            )[0]
            for slug, name, description in [
                ("the-edit", "The Edit", "Curated essentials from independent makers."),
                ("field-market", "Field Market", "Useful objects, chosen with care."),
            ]
        }

        products = [
            {
                "slug": "featherbook-14",
                "name": "Featherbook 14",
                "subtitle": "Lightweight laptop, all-day battery",
                "summary": "A crisp 14-inch display and quiet performance for work and travel.",
                "description": (
                    "A considered everyday laptop with a bright display, fast storage, "
                    "and a light aluminium body."
                ),
                "sku": "FB-14-2026",
                "category": categories["electronics"],
                "brand": brands["northstar"],
                "seller": None,
                "price": Decimal("129900000"),
                "stock": 18,
                "sales_count": 240,
                "is_featured": True,
                "tag": "work-ready",
                "image": "https://images.unsplash.com/photo-1496181133206-80ce9b88a853?auto=format&fit=crop&w=1000&q=85",
                "alt": "Slim laptop on a wooden desk",
            },
            {
                "slug": "studio-headphones",
                "name": "Studio Headphones",
                "subtitle": "Warm sound, soft-touch finish",
                "summary": "Comfortable over-ear headphones for focus and long journeys.",
                "description": (
                    "Balanced sound, cushioned ear cups, and a foldable frame made for daily use."
                ),
                "sku": "MH-ST-01",
                "category": categories["electronics"],
                "brand": brands["morrow"],
                "seller": sellers["the-edit"],
                "price": Decimal("24500000"),
                "stock": 36,
                "sales_count": 180,
                "is_featured": True,
                "tag": "bestseller",
                "image": "https://images.unsplash.com/photo-1505740420928-5e560c06d30e?auto=format&fit=crop&w=1000&q=85",
                "alt": "Wireless headphones in a warm studio setting",
            },
            {
                "slug": "field-watch",
                "name": "Field Watch",
                "subtitle": "A clean face, made for every day",
                "summary": "A refined everyday watch with a comfortable woven strap.",
                "description": (
                    "A restrained dial, dependable movement, and a strap that feels comfortable "
                    "from morning to evening."
                ),
                "sku": "FM-WT-22",
                "category": categories["electronics"],
                "brand": brands["northstar"],
                "seller": sellers["field-market"],
                "price": Decimal("38900000"),
                "stock": 11,
                "sales_count": 96,
                "is_featured": False,
                "tag": "new-arrival",
                "image": "https://images.unsplash.com/photo-1523275335684-37898b6baf30?auto=format&fit=crop&w=1000&q=85",
                "alt": "Minimal watch with a pale strap",
            },
            {
                "slug": "everyday-tee",
                "name": "Everyday Tee",
                "subtitle": "Soft cotton, easy fit",
                "summary": "A wardrobe staple with a smooth hand-feel and a relaxed silhouette.",
                "description": (
                    "Cut from heavyweight cotton with a relaxed shape and reinforced neckline."
                ),
                "sku": "FO-TEE-01",
                "category": categories["fashion"],
                "brand": brands["forma"],
                "seller": sellers["the-edit"],
                "price": Decimal("8500000"),
                "stock": 52,
                "sales_count": 312,
                "is_featured": True,
                "tag": "bestseller",
                "image": "https://images.unsplash.com/photo-1521572163474-6864f9cf17ab?auto=format&fit=crop&w=1000&q=85",
                "alt": "Folded white cotton t-shirt",
            },
            {
                "slug": "weekend-tote",
                "name": "Weekend Tote",
                "subtitle": "Room for the little extras",
                "summary": "A sturdy canvas tote for errands, books, and short trips.",
                "description": (
                    "Durable canvas, reinforced handles, and an interior pocket "
                    "for everyday essentials."
                ),
                "sku": "FO-TOTE-04",
                "category": categories["fashion"],
                "brand": brands["forma"],
                "seller": sellers["field-market"],
                "price": Decimal("11200000"),
                "stock": 24,
                "sales_count": 81,
                "is_featured": False,
                "tag": "everyday",
                "image": "https://images.unsplash.com/photo-1590874103328-eac38a683ce7?auto=format&fit=crop&w=1000&q=85",
                "alt": "Canvas tote bag with everyday essentials",
            },
            {
                "slug": "ceramic-breakfast-set",
                "name": "Ceramic Breakfast Set",
                "subtitle": "Hand-finished stoneware",
                "summary": "A pair of durable ceramic pieces for slow mornings.",
                "description": (
                    "A handmade-feel stoneware set with a soft glaze and an easy-to-clean finish."
                ),
                "sku": "HH-CER-08",
                "category": categories["home"],
                "brand": brands["hearth"],
                "seller": sellers["field-market"],
                "price": Decimal("7600000"),
                "stock": 29,
                "sales_count": 67,
                "is_featured": True,
                "tag": "home-edit",
                "image": "https://images.unsplash.com/photo-1490312278390-ab64016e0aa9?auto=format&fit=crop&w=1000&q=85",
                "alt": "Minimal ceramic tableware on linen",
            },
            {
                "slug": "arc-desk-lamp",
                "name": "Arc Desk Lamp",
                "subtitle": "Soft light for late hours",
                "summary": "A compact desk lamp with a warm, adjustable glow.",
                "description": (
                    "A small metal task lamp with a weighted base and an adjustable shade."
                ),
                "sku": "HH-LAMP-02",
                "category": categories["home"],
                "brand": brands["hearth"],
                "seller": None,
                "price": Decimal("11800000"),
                "stock": 15,
                "sales_count": 43,
                "is_featured": False,
                "tag": "workspace",
                "image": "https://images.unsplash.com/photo-1507473885765-e6ed057f782c?auto=format&fit=crop&w=1000&q=85",
                "alt": "Warm desk lamp beside a notebook",
            },
        ]

        seeded_products: list[Product] = []
        for item in products:
            product, _ = Product.objects.update_or_create(
                slug=item["slug"],
                defaults={
                    key: value
                    for key, value in item.items()
                    if key not in {"slug", "tag", "image", "alt"}
                }
                | {"status": ProductStatus.ACTIVE, "has_variants": False},
            )
            tag, _ = Tag.objects.get_or_create(name=item["tag"], defaults={"slug": item["tag"]})
            product.tags.add(tag)
            ProductImage.objects.update_or_create(
                product=product,
                is_primary=True,
                defaults={"url": item["image"], "alt": item["alt"], "order": 0},
            )
            seeded_products.append(product)

        ProductOffer.objects.update_or_create(
            product=seeded_products[1],
            seller=sellers["field-market"],
            variant=None,
            defaults={
                "sku": "FM-MH-ST-01",
                "price": Decimal("23900000"),
                "stock": 7,
                "condition": "new",
                "lead_time_days": 2,
                "is_active": True,
            },
        )

        discount, _ = Discount.objects.update_or_create(
            name="Welcome Week",
            defaults={
                "kind": DiscountKind.PERCENT,
                "value": Decimal("10.00"),
                "starts_at": timezone.now() - timezone.timedelta(days=1),
                "ends_at": timezone.now() + timezone.timedelta(days=30),
            },
        )
        discount.products.set([seeded_products[0], seeded_products[3]])

        collection, _ = Collection.objects.update_or_create(
            slug="staff-picks",
            defaults={"name": "Staff picks", "description": "A few things we keep reaching for."},
        )
        CollectionItem.objects.update_or_create(
            collection=collection, product=seeded_products[0], defaults={"order": 0}
        )
        CollectionItem.objects.update_or_create(
            collection=collection, product=seeded_products[3], defaults={"order": 1}
        )

        ShippingMethod.objects.update_or_create(
            name="Standard delivery",
            defaults={
                "description": "Reliable delivery in 2–4 business days.",
                "price": Decimal("450000"),
                "free_from": Decimal("50000000"),
                "min_days": 2,
                "max_days": 4,
                "is_active": True,
            },
        )
        ShippingMethod.objects.update_or_create(
            name="Express delivery",
            defaults={
                "description": "Priority delivery on the next business day.",
                "price": Decimal("950000"),
                "min_days": 1,
                "max_days": 1,
                "is_active": True,
                "order": 1,
            },
        )
        coupon, _ = Coupon.objects.update_or_create(
            code="WELCOME",
            defaults={"percent": Decimal("5.00")},
        )

        agent = self._ensure_agent()
        self._seed_shop_extras(shopper, seeded_products, coupon)
        self._seed_cms()
        self._seed_notifications(shopper)
        self._seed_support(shopper, agent)
        self._seed_wallet(shopper)
        self._seed_club(shopper)
        self._seed_file(shopper)
        self._seed_flags(shopper)
        self._seed_webhooks(shopper)
        self._seed_audit(shopper, seeded_products[0])
        self._seed_extended_scenarios(shopper, agent)
        # The generated sitemap points at the demo's real Flutter page routes.
        # Preserve an editor's explicitly configured non-demo canonical URL.
        for page in CmsPage.objects.all():
            if not page.og_url or "example.test" in page.og_url:
                page.og_url = f"http://localhost:5173/stories/{page.slug}"
                page.save()

        self.stdout.write(
            self.style.SUCCESS(
                f"Seeded {Product.objects.count()} product records, "
                f"{len(categories)} shop categories, "
                "orders, CMS pages, notifications, support, wallet, club, files, flags, "
                "webhooks, audit entries, and shopper@example.test "
                "(password: demo-pass-123)."
            )
        )

    def _ensure_agent(self) -> AbstractBaseUser:
        User = get_user_model()
        agent, _ = User.objects.get_or_create(
            username="agent@example.test",
            defaults={"email": "agent@example.test", "is_staff": True},
        )
        agent.email = "agent@example.test"
        agent.is_staff = True
        agent.is_superuser = True  # Local demo operator may exercise every admin workflow.
        agent.set_password("demo-pass-123")
        agent.save()
        return agent

    def _seed_shop_extras(
        self, shopper: AbstractBaseUser, products: list[Product], coupon: Coupon
    ) -> None:
        """Populate the shop's filter, variant, order, payment, invoice, and cart paths."""
        laptop, headphones, _watch, tee, tote, ceramics, lamp = products
        Product.objects.filter(pk__in=(headphones.pk, tee.pk)).update(has_variants=False)
        electronics = Category.objects.get(slug="electronics")
        fashion = Category.objects.get(slug="fashion")
        for category, name, code, choices, required, is_variant in [
            (electronics, "Colour", "colour", ["Midnight", "Sand"], False, True),
            (electronics, "Storage", "storage", ["256 GB", "512 GB"], True, False),
            (fashion, "Size", "size", ["S", "M", "L"], True, True),
        ]:
            attribute, _ = CategoryAttribute.objects.update_or_create(
                category=category,
                code=code,
                defaults={
                    "name": name,
                    "attribute_type": "choice",
                    "choices": choices,
                    "required": required,
                    "is_variant": is_variant,
                    "is_filterable": True,
                },
            )
            if not is_variant:
                ProductAttribute.objects.update_or_create(
                    product=laptop, attribute=attribute, defaults={"value": "512 GB"}
                )

        for product, label, options, sku, stock in [
            (headphones, "Midnight", {"colour": "Midnight"}, "MH-ST-01-MID", 12),
            (headphones, "Sand", {"colour": "Sand"}, "MH-ST-01-SND", 9),
            (tee, "Small", {"size": "S"}, "FO-TEE-01-S", 16),
            (tee, "Medium", {"size": "M"}, "FO-TEE-01-M", 20),
        ]:
            ProductVariant.objects.update_or_create(
                product=product,
                sku=sku,
                defaults={"name": label, "options": options, "stock": stock},
            )
            Product.objects.filter(pk=product.pk).update(has_variants=True, stock=0)

        Review.objects.update_or_create(
            product=headphones,
            user=shopper,
            defaults={
                "rating": 5,
                "title": "Comfortable all day",
                "body": "Clear sound, soft ear cups, and no fatigue after a long work session.",
                "status": "approved",
            },
        )
        ProductLike.objects.get_or_create(product=lamp, user=shopper)

        order, _ = Order.objects.update_or_create(
            number="DEMO-ORDER-001",
            defaults={
                "user": shopper,
                "status": "paid",
                "currency": "IRR",
                "shipping_address": {
                    "full_name": "Demo Shopper",
                    "phone": "+10000000000",
                    "country": "US",
                    "city": "New York",
                    "postal_code": "10001",
                    "line1": "100 Demo Avenue",
                },
                "shipping_method": ShippingMethod.objects.get(name="Standard delivery"),
                "coupon": coupon,
                "subtotal": Decimal("24500000"),
                "coupon_discount": Decimal("1225000"),
                "shipping_total": Decimal("450000"),
                "tax_total": Decimal("0"),
                "total": Decimal("23725000"),
                "note": "Demo order seeded for storefront walkthrough.",
            },
        )
        OrderItem.objects.update_or_create(
            order=order,
            sku="MH-ST-01",
            defaults={
                "product": headphones,
                "offer": None,
                "variant": None,
                "seller": headphones.seller,
                "product_name": headphones.name,
                "seller_name": headphones.seller.name if headphones.seller else "The Edit",
                "quantity": 1,
                "unit_price": Decimal("24500000"),
                "tax_rate": Decimal("0"),
                "line_total": Decimal("24500000"),
            },
        )
        OrderEvent.objects.get_or_create(
            order=order,
            status="paid",
            defaults={"note": "Demo payment recorded.", "actor": shopper},
        )
        Payment.objects.get_or_create(
            order=order,
            provider_reference="demo-payment-001",
            defaults={
                "provider": "manual",
                "status": "succeeded",
                "amount": order.total,
                "currency": order.currency,
                "paid_at": timezone.now(),
            },
        )
        Invoice.objects.get_or_create(
            order=order,
            defaults={"number": "INV-DEMO-0001", "notes": "Demo invoice; no real charge was made."},
        )
        InventoryReservation.objects.get_or_create(
            order=order,
            product=headphones,
            variant=None,
            offer=None,
            defaults={"quantity": 1, "released_at": timezone.now()},
        )

        cart, _ = Cart.objects.get_or_create(user=shopper)
        for product in (tote, ceramics):
            CartItem.objects.update_or_create(
                cart=cart,
                product=product,
                variant=None,
                offer=None,
                defaults={"quantity": 1},
            )

    def _seed_cms(self) -> None:
        """Create a published page, reusable content, navigation, SEO, and an event."""
        now = timezone.now()
        CmsSiteSettings.objects.update_or_create(
            pk=CmsSiteSettings.SINGLETON_ID,
            defaults={
                "name": {"en-us": "The Edit"},
                "tagline": {"en-us": "Thoughtfully chosen essentials"},
                "description": {"en-us": "A curated storefront and package demonstration."},
                "og_title": {"en-us": "The Edit — Storefront Demo"},
                "og_description": {"en-us": "Explore the django-ninja-starter showcase."},
                "og_image": "https://images.unsplash.com/photo-1490481651871-ab68de25d43d?auto=format&fit=crop&w=1200&q=85",
                "og_url": "http://localhost:5173/",
                "sitemap_enabled": True,
                "sitemap_base_url": "http://localhost:5173/stories",
                "contact": {"email": "hello@example.test"},
                "social_links": [{"label": "Instagram", "url": "https://example.test/social"}],
                "extra": {"demo": True, "package": "django-ninja-starter"},
            },
        )
        page, _ = CmsPage.objects.update_or_create(
            slug="about-the-edit",
            defaults={
                "name": "About The Edit",
                "status": "published",
                "published_at": now,
                "order": 1,
                "title": {"en-us": "About The Edit"},
                "description": {"en-us": "How we choose useful, lasting products."},
                "og_title": {"en-us": "About The Edit"},
                "og_description": {"en-us": "A small team, a thoughtful catalogue."},
                "in_sitemap": True,
            },
        )
        section, _ = CmsSection.objects.update_or_create(
            page=page,
            slug="story",
            defaults={"name": "Our story", "order": 0, "is_active": True},
        )
        for slug, name, field_type, value, order in [
            ("headline", "Headline", "text", "Good things, well chosen.", 0),
            (
                "body",
                "Story",
                "markdown",
                "We bring together everyday products with useful design and lasting materials.",
                1,
            ),
        ]:
            CmsField.objects.update_or_create(
                section=section,
                slug=slug,
                defaults={
                    "name": name,
                    "field_type": field_type,
                    "required": True,
                    "order": order,
                    "values": {"en-us": value},
                },
            )
        footer, _ = CmsSection.objects.update_or_create(
            page=None,
            slug="site-footer",
            defaults={"name": "Site footer", "order": 99, "is_active": True},
        )
        CmsField.objects.update_or_create(
            section=footer,
            slug="footer-note",
            defaults={
                "name": "Footer note",
                "field_type": "text",
                "order": 0,
                "values": {"en-us": "Made for everyday use."},
            },
        )
        CmsSectionPlacement.objects.update_or_create(
            page=page, section=footer, defaults={"order": 1, "is_active": True}
        )
        menu, _ = CmsMenu.objects.update_or_create(
            slug="primary", defaults={"name": "Primary navigation", "is_active": True}
        )
        CmsMenuItem.objects.update_or_create(
            menu=menu,
            page=page,
            defaults={"label": {"en-us": "Our story"}, "order": 0, "is_active": True},
        )
        CmsSiteEvent.objects.update_or_create(
            name="Review the seasonal collection",
            defaults={
                "kind": "content",
                "happens_on": timezone.localdate() + timezone.timedelta(days=30),
                "repeats_yearly": True,
                "remind_days_before": 7,
                "notes": "Refresh featured products and the homepage collection.",
                "url": "http://localhost:8000/admin/",
                "is_active": True,
            },
        )

    def _seed_notifications(self, shopper: AbstractBaseUser) -> None:
        """Create both user-targeted and global notices with their receipt state."""
        for subject, body, level, link in [
            (
                "Your order is confirmed",
                "Order DEMO-ORDER-001 is ready for the next step.",
                "info",
                "/orders/DEMO-ORDER-001",
            ),
            (
                "A new collection is here",
                "Explore the latest staff picks from The Edit.",
                "success",
                "/collections/staff-picks",
            ),
        ]:
            notice, _ = Notification.objects.update_or_create(
                audience="user",
                recipient=shopper,
                subject=subject,
                defaults={"body": body, "level": level, "link": link, "data": {"demo": True}},
            )
            NotificationReceipt.objects.get_or_create(notification=notice, user=shopper)
        global_notice, _ = Notification.objects.update_or_create(
            audience="global",
            recipient=None,
            subject="Welcome to The Edit",
            defaults={
                "body": "This storefront is a live demo of the starter package.",
                "level": "info",
                "link": "/package-features",
                "data": {"demo": True},
            },
        )
        NotificationReceipt.objects.get_or_create(notification=global_notice, user=shopper)

    def _seed_support(self, shopper: AbstractBaseUser, agent: AbstractBaseUser) -> None:
        """Create a staffed ticket with categories, tags, participants, and replies."""
        category, _ = SupportCategory.objects.update_or_create(
            slug="orders-and-delivery",
            defaults={
                "name": "Orders and delivery",
                "description": "Questions about orders, shipping, and returns.",
                "default_priority": "normal",
                "first_response_minutes": 60,
                "resolution_minutes": 1440,
                "is_active": True,
                "order": 0,
            },
        )
        tag, _ = SupportTag.objects.update_or_create(
            slug="delivery", defaults={"name": "Delivery", "colour": "#356b5a"}
        )
        CannedReply.objects.update_or_create(
            title="Delivery tracking",
            defaults={
                "body": "We can help track your order. Please share the order number.",
                "category": category,
                "is_active": True,
            },
        )
        ticket, _ = SupportTicket.objects.get_or_create(
            client=shopper,
            subject="Where can I find my order status?",
            defaults={
                "category": category,
                "status": "open",
                "priority": "normal",
                "assignee": agent,
                "data": {"order_number": "DEMO-ORDER-001", "demo": True},
            },
        )
        ticket.tags.add(tag)
        for user, role in ((shopper, "client"), (agent, "agent")):
            SupportParticipant.objects.get_or_create(
                ticket=ticket,
                user=user,
                defaults={"role": role, "last_read_at": timezone.now()},
            )
        for author, body in (
            (shopper, "I placed an order and would like to check its status."),
            (agent, "Your order is confirmed. You can follow updates from the Orders page."),
        ):
            SupportMessage.objects.get_or_create(
                ticket=ticket,
                author=author,
                body=body,
                defaults={"kind": "reply", "visibility": "public"},
            )

        upload_key = "files/support-demo-order-note.txt"
        upload_content = b"Demo attachment for the sample support conversation.\n"
        if not default_storage.exists(upload_key):
            upload_key = default_storage.save(upload_key, ContentFile(upload_content))
        upload, _ = SupportUpload.objects.get_or_create(
            owner=shopper,
            name="order-note.txt",
            defaults={
                "url": default_storage.url(upload_key),
                "content_type": "text/plain",
                "size": len(upload_content),
            },
        )
        customer_message = SupportMessage.objects.get(
            ticket=ticket,
            author=shopper,
            body="I placed an order and would like to check its status.",
        )
        SupportAttachment.objects.get_or_create(
            message=customer_message,
            upload=upload,
            defaults={
                "name": upload.name,
                "url": upload.url,
                "content_type": upload.content_type,
                "size": upload.size,
            },
        )

    def _seed_wallet(self, shopper: AbstractBaseUser) -> None:
        """Show configured payment rails, fee rules, a charge, and ledger states."""
        wallet, _ = Wallet.objects.get_or_create(
            user=shopper, currency="IRR", defaults={"status": "active"}
        )
        bank_method, _ = PaymentMethod.objects.update_or_create(
            code="demo-bank-transfer",
            defaults={
                "name": "Demo bank transfer",
                "rail": "bank_transfer",
                "description": "A bank transfer that waits for operator approval.",
                "instructions": "Use the demo reference shown on the request.",
                "icon": "account_balance",
                "is_enabled": True,
                "supports_deposit": True,
                "supports_withdrawal": True,
                "requires_approval": True,
                "min_amount": Decimal("100000"),
                "max_amount": Decimal("500000000"),
                "position": 1,
                "config": {"demo": True, "account_hint": "DEMO-IR-0001"},
            },
        )
        card_method, _ = PaymentMethod.objects.update_or_create(
            code="demo-card",
            defaults={
                "name": "Demo card",
                "rail": "card",
                "description": "An instantly confirmed demo card deposit.",
                "instructions": "No real payment is processed by this example.",
                "icon": "credit_card",
                "is_enabled": True,
                "supports_deposit": True,
                "supports_withdrawal": False,
                "requires_approval": False,
                "min_amount": Decimal("10000"),
                "max_amount": Decimal("100000000"),
                "position": 0,
                "config": {"demo": True, "processor": "example.test"},
            },
        )
        crypto_method, _ = PaymentMethod.objects.update_or_create(
            code="demo-crypto",
            defaults={
                "name": "Demo crypto transfer",
                "rail": "crypto",
                "description": "A configured asset rail with a chain-specific network.",
                "instructions": "Use the network shown for the selected asset.",
                "icon": "currency_bitcoin",
                "is_enabled": True,
                "supports_deposit": True,
                "supports_withdrawal": True,
                "requires_approval": True,
                "min_amount": Decimal("0.0001"),
                "max_amount": Decimal("100000"),
                "position": 2,
                "config": {"demo": True},
            },
        )
        for method, currency, minimum, maximum, decimals in (
            (bank_method, "IRR", "100000", "500000000", 0),
            (card_method, "IRR", "10000", "100000000", 0),
            (crypto_method, "USDT", "1", "100000", 2),
        ):
            MethodCurrency.objects.update_or_create(
                method=method,
                currency=currency,
                defaults={
                    "min_amount": Decimal(minimum),
                    "max_amount": Decimal(maximum),
                    "display_decimals": decimals,
                    "is_enabled": True,
                    "position": 0,
                },
            )
        usdt = MethodCurrency.objects.get(method=crypto_method, currency="USDT")
        network, _ = MethodNetwork.objects.update_or_create(
            asset=usdt,
            code="demo-trc20",
            defaults={
                "name": "Demo Tron network",
                "confirmations": 12,
                "address_pattern": r"^T[A-Za-z0-9]{33}$",
                "network_fee": Decimal("1"),
                "min_amount": Decimal("1"),
                "max_amount": Decimal("100000"),
                "deposit_address": "",
                "explorer_url": "https://example.test/explorer",
                "is_enabled": True,
                "position": 0,
            },
        )
        commission, _ = MethodFee.objects.update_or_create(
            method=card_method,
            currency=MethodCurrency.objects.get(method=card_method, currency="IRR"),
            label="Demo processing commission",
            defaults={
                "kind": "commission",
                "applies_to": "credit",
                "percent": Decimal("2.9"),
                "fixed": Decimal("0"),
                "basis": "gross",
                "minimum": Decimal("0"),
                "maximum": Decimal("0"),
                "absorbed": False,
                "is_enabled": True,
                "position": 0,
            },
        )
        tax, _ = MethodFee.objects.update_or_create(
            method=card_method,
            currency=MethodCurrency.objects.get(method=card_method, currency="IRR"),
            label="Demo fee tax",
            defaults={
                "kind": "tax",
                "applies_to": "credit",
                "percent": Decimal("20"),
                "fixed": Decimal("0"),
                "basis": "charges",
                "minimum": Decimal("0"),
                "maximum": Decimal("0"),
                "absorbed": False,
                "is_enabled": True,
                "position": 1,
            },
        )
        ExchangeRate.objects.update_or_create(
            base="USD",
            quote="IRR",
            source="demo-seed; illustrative only",
            defaults={
                "rate": Decimal("500000"),
                "margin_percent": Decimal("1"),
                "effective_from": timezone.now().replace(microsecond=0),
                "is_enabled": True,
            },
        )
        WalletEntry.objects.update_or_create(
            wallet=wallet,
            reference="seed-demo-bonus",
            defaults={
                "kind": "bonus",
                "method": "system",
                "amount": Decimal("500000000"),
                "currency": "IRR",
                "gross_amount": Decimal("500000000"),
                "status": "done",
                "description": "Demo welcome wallet credit; no real funds.",
                "metadata": {"demo": True},
            },
        )
        charged_entry, _ = WalletEntry.objects.update_or_create(
            wallet=wallet,
            reference="seed-demo-card-deposit",
            defaults={
                "kind": "deposit",
                "method": "card",
                "payment_method": card_method,
                "amount": Decimal("965200"),
                "currency": "IRR",
                "gross_amount": Decimal("1000000"),
                "fee_total": Decimal("34800"),
                "status": "done",
                "description": "Demo deposit with itemized fees; no real charge.",
                "metadata": {"demo": True, "network_id": str(network.pk)},
            },
        )
        for fee, kind, amount, percent, position in (
            (commission, "commission", "29000", "2.9", 0),
            (tax, "tax", "5800", "20", 1),
        ):
            WalletCharge.objects.get_or_create(
                entry=charged_entry,
                fee=fee,
                defaults={
                    "kind": kind,
                    "label": fee.label,
                    "percent": Decimal(percent),
                    "amount": Decimal(amount),
                    "absorbed": False,
                    "position": position,
                },
            )
        WalletEntry.objects.update_or_create(
            wallet=wallet,
            reference="seed-demo-pending-deposit",
            defaults={
                "kind": "deposit",
                "method": "bank_transfer",
                "payment_method": bank_method,
                "approval": "requested",
                "amount": Decimal("2000000"),
                "gross_amount": Decimal("2000000"),
                "currency": "IRR",
                "status": "pending",
                "description": "Example pending deposit; not included in the balance.",
                "metadata": {"demo": True},
            },
        )

    def _seed_club(self, shopper: AbstractBaseUser) -> None:
        """Create a level ladder, active member, completed mission, and XP award."""
        club, _ = Club.objects.update_or_create(
            slug="the-edit-club",
            defaults={
                "name": "The Edit Club",
                "description": "Earn points for exploring and shopping the collection.",
                "status": "active",
                "join_policy": "open",
                "metadata": {"demo": True},
            },
        )
        levels = ((1, "Curious", 0), (2, "Regular", 250), (3, "Collector", 750))
        for position, name, threshold in levels:
            ClubLevel.objects.update_or_create(
                club=club,
                position=position,
                defaults={
                    "name": name,
                    "xp_required": threshold,
                    "perks": f"{name} member benefits",
                },
            )
        membership, _ = Membership.objects.get_or_create(
            user=shopper, club=club, defaults={"status": "active"}
        )
        mission, _ = Mission.objects.update_or_create(
            club=club,
            code="complete-first-order",
            defaults={
                "title": "Complete your first order",
                "description": "Earn points after your first paid order.",
                "event": "shop.order.paid",
                "criteria": {"min_value": 1},
                "xp": 100,
                "repeat": "once",
                "target_count": 1,
                "is_enabled": True,
            },
        )
        # Repeatable rewards are driven by committed package signals, not client claims.
        for code, title, description, event, xp, repeat in (
            (
                "shop-again",
                "Find your next favourite",
                "Earn 75 XP for every paid order.",
                "shop.order.paid",
                75,
                "every_time",
            ),
            (
                "daily-visit",
                "A little daily inspiration",
                "Sign in to earn a daily welcome reward.",
                "accounts.user.signed_in",
                10,
                "daily",
            ),
            (
                "share-a-review",
                "Share your experience",
                "Earn XP when your review is published.",
                "shop.review.published",
                25,
                "every_time",
            ),
        ):
            Mission.objects.update_or_create(
                club=club,
                code=code,
                defaults={
                    "title": title,
                    "description": description,
                    "event": event,
                    "xp": xp,
                    "repeat": repeat,
                    "target_count": 1,
                    "is_enabled": True,
                },
            )
        progress, _ = MissionProgress.objects.update_or_create(
            membership=membership,
            mission=mission,
            defaults={"count": 1, "completions": 1, "last_completed_at": timezone.now()},
        )
        CountedOccurrence.objects.get_or_create(
            progress=progress,
            reference="seed-demo-order-paid-001",
        )
        XpAward.objects.get_or_create(
            reference="seed-demo-first-order",
            defaults={
                "membership": membership,
                "club": club,
                "mission": mission,
                "xp": 100,
                "reason": "Completed the demo first order.",
                "metadata": {"demo": True, "progress_id": str(progress.pk)},
            },
        )

    def _seed_file(self, shopper: AbstractBaseUser) -> None:
        """Write a harmless local example file and register it in the file app."""
        key = "files/demo-catalog-guide.txt"
        content = (
            "The Edit Storefront Demo\n"
            "This example file is registered through django-ninja-starter's file app.\n"
            "It is local demo content and contains no customer data.\n"
        )
        encoded = content.encode("utf-8")
        if not default_storage.exists(key):
            key = default_storage.save(key, ContentFile(encoded))
        StoredFile.objects.get_or_create(
            storage_key=key,
            defaults={
                "owner": shopper,
                "name": "demo-catalog-guide.txt",
                "content_type": "text/plain",
                "size": len(encoded),
            },
        )

    def _seed_flags(self, shopper: AbstractBaseUser) -> None:
        """Enable representative global flags and a per-account override."""
        for key, description in (
            ("new-checkout", "Show the demo checkout flow."),
            ("editorial-homepage", "Enable the editorial homepage blocks."),
            ("wallet-preview", "Show the wallet demo section."),
        ):
            flag, _ = Flag.objects.update_or_create(
                key=key,
                defaults={
                    "description": description,
                    "is_enabled": True,
                    "rollout_percentage": None,
                },
            )
            FlagOverride.objects.update_or_create(
                flag=flag, user=shopper, defaults={"is_enabled": True}
            )

    def _seed_webhooks(self, shopper: AbstractBaseUser) -> None:
        """Create a reserved example.test endpoint and an unsent sample delivery."""
        endpoint, _ = WebhookEndpoint.objects.update_or_create(
            owner=shopper,
            url="https://example.test/hooks/storefront-demo",
            defaults={
                "events": ["shop.order.paid", "shop.order.shipped"],
                "secret": "demo-only-webhook-signing-secret-not-for-production",
                "is_active": True,
            },
        )
        WebhookDelivery.objects.get_or_create(
            endpoint=endpoint,
            event="shop.order.paid",
            payload={"order_number": "DEMO-ORDER-001", "currency": "IRR", "demo": True},
            defaults={"status": "pending", "attempts": 0, "next_attempt_at": timezone.now()},
        )

    def _seed_audit(self, shopper: AbstractBaseUser, product: Product) -> None:
        """Append one audit record without duplicating it on later seed runs."""
        target_model, target_id = product._meta.label_lower, str(product.pk)
        if not AuditEntry.objects.filter(
            actor=shopper,
            action="seeded",
            target_model=target_model,
            target_id=target_id,
        ).exists():
            AuditEntry.objects.create(
                actor=shopper,
                action="seeded",
                target_model=target_model,
                target_id=target_id,
                changes={"demo": [None, "sample product catalogue"]},
                ip="127.0.0.1",
            )

    def _seed_extended_scenarios(self, shopper: AbstractBaseUser, agent: AbstractBaseUser) -> None:
        """Populate the customer, editor, operator and community journeys."""
        from apps.club.services import club_service
        from apps.support.services import support_service

        PhoneNumber.objects.update_or_create(
            number="+10000000000",
            defaults={
                "user": shopper,
                "is_verified": True,
                "is_primary": True,
                "verified_at": timezone.now(),
            },
        )
        member, _ = get_user_model().objects.get_or_create(
            username="member@example.test", defaults={"email": "member@example.test"}
        )
        member.set_password("demo-pass-123")
        member.save()
        club_service.join(member, "the-edit-club")
        if not XpAward.objects.filter(reference="seed-demo-member-xp").exists():
            club_service.grant(
                member,
                xp=350,
                reason="Demo community contribution",
                reference="seed-demo-member-xp",
                by=agent,
            )
        if not SupportTicket.objects.filter(slug="the-edit-community").exists():
            channel = support_service.create_channel(
                shopper,
                "The Edit Community",
                slug="the-edit-community",
                body="Welcome! Share your favourite finds and questions here.",
            )
            support_service.join_room(member, channel["id"])
        if not SupportTicket.objects.filter(
            kind="group", subject="Weekend collection club"
        ).exists():
            support_service.create_group(
                shopper,
                "Weekend collection club",
                [member.pk],
                body="Let us compare our weekend favourites.",
            )
        support_service.direct(shopper, member.pk)

        # All field kinds are demonstrated in published content; drafts and future
        # publication stay absent from public reads, as the package requires.
        page, _ = CmsPage.objects.update_or_create(
            slug="field-guide",
            defaults={
                "name": "The field guide",
                "status": "published",
                "published_at": timezone.now(),
                "title": {"en-us": "The field guide", "fr": "Le guide"},
                "description": {"en-us": "Care, materials and everyday inspiration."},
            },
        )
        section, _ = CmsSection.objects.get_or_create(
            page=page, slug="materials", defaults={"name": "Materials & care"}
        )
        sample_image = "https://images.unsplash.com/photo-1490481651871-ab68de25d43d?auto=format&fit=crop&w=900&q=85"
        fields = [
            ("headline", "text", "Made for the long run"),
            ("intro", "textarea", "Buy thoughtfully. Care for what you own. Enjoy it for longer."),
            (
                "care",
                "markdown",
                "## A little care goes a long way\nWash gently and repair when you can.",
            ),
            ("story", "html", "<p>Good design belongs in <strong>everyday life</strong>.</p>"),
            ("material", "select", "Cotton"),
            ("weight", "number", 240),
            ("reusable", "boolean", True),
            ("release-date", "date", "2026-12-01"),
            ("editorial-time", "datetime", "2026-12-01T10:00:00Z"),
            ("email", "email", "hello@example.test"),
            ("phone", "phone", "+10000000000"),
            ("website", "url", "https://example.test"),
            ("accent", "color", "#254d43"),
            ("related-page", "page", "about-the-edit"),
            ("link", "link", {"url": "/", "title": "Explore the collection", "meta": {}}),
            (
                "image",
                "image",
                {
                    "url": sample_image,
                    "title": "Everyday essentials",
                    "alt": "A thoughtful wardrobe",
                    "meta": {},
                },
            ),
            (
                "file",
                "file",
                {
                    "url": "/media/files/demo-catalog-guide.txt",
                    "title": "Download the care guide",
                    "alt": "",
                    "meta": {},
                },
            ),
            ("contact", "contact", {"email": "hello@example.test", "phone": "+10000000000"}),
            ("details", "json", {"materials": ["cotton", "canvas"], "care": "gentle wash"}),
        ]
        for order, (slug, kind, value) in enumerate(fields):
            CmsField.objects.update_or_create(
                section=section,
                slug=slug,
                defaults={
                    "name": slug.replace("-", " ").title(),
                    "field_type": kind,
                    "order": order,
                    "options": ["Cotton", "Canvas"] if kind == "select" else [],
                    "values": {"en-us": value, "fr": value},
                },
            )
        for slug, status, published_at in (
            ("preview-next-season", "draft", None),
            ("future-collection", "published", timezone.now() + timezone.timedelta(days=14)),
        ):
            CmsPage.objects.update_or_create(
                slug=slug,
                defaults={
                    "name": slug.replace("-", " ").title(),
                    "status": status,
                    "published_at": published_at,
                    "title": {"en-us": slug.replace("-", " ").title()},
                },
            )
        backorder, _ = Product.objects.update_or_create(
            slug="made-to-order-shelf",
            defaults={
                "name": "Made-to-order Shelf",
                "sku": "DEMO-SHELF-01",
                "category": Category.objects.get(slug="home"),
                "price": Decimal("18000000"),
                "stock": 0,
                "allow_backorder": True,
                "status": "active",
                "summary": "Made for your space. Available to order while our next batch is prepared.",  # noqa: E501
                "description": "A demonstration of the package's backorder policy.",
            },
        )
        ProductOffer.objects.update_or_create(
            product=backorder,
            seller=Seller.objects.get(slug="field-market"),
            defaults={
                "price": Decimal("15000000"),
                "stock": 3,
                "condition": "refurbished",
                "sku": "DEMO-SHELF-REF",
                "lead_time_days": 3,
            },
        )
        Product.objects.update_or_create(
            slug="archive-sample",
            defaults={
                "name": "Archive sample",
                "sku": "DEMO-ARCHIVE-01",
                "category": Category.objects.get(slug="home"),
                "price": Decimal("1000000"),
                "stock": 0,
                "status": "archived",
                "summary": "A non-purchasable archived catalogue record.",
            },
        )
        Flag.objects.update_or_create(
            key="community-rollout",
            defaults={
                "description": "Stable percentage rollout example",
                "is_enabled": True,
                "rollout_percentage": 50,
            },
        )
        Flag.objects.update_or_create(
            key="seasonal-launch",
            defaults={
                "description": "An intentionally disabled feature",
                "is_enabled": False,
            },
        )

        # Extra examples expose conversion, all notice levels and later order states.
        MethodCurrency.objects.update_or_create(
            method=PaymentMethod.objects.get(code="demo-card"),
            currency="USD",
            defaults={
                "min_amount": Decimal("1"),
                "max_amount": Decimal("1000"),
                "display_decimals": 2,
                "is_enabled": True,
            },
        )
        for level in ("warning", "error"):
            Notification.objects.update_or_create(
                recipient=shopper,
                audience="user",
                subject=f"Demo {level} notice",
                defaults={"body": "An example operational notification.", "level": level},
            )
        for status in ("pending", "processing", "shipped", "completed", "cancelled", "refunded"):
            order, _ = Order.objects.update_or_create(
                number=f"DEMO-{status.upper()}-001",
                defaults={
                    "user": shopper,
                    "status": status,
                    "currency": "IRR",
                    "subtotal": Decimal("11200000"),
                    "shipping_total": Decimal("450000"),
                    "total": Decimal("11650000"),
                    "shipping_address": {
                        "full_name": "Demo Shopper",
                        "line1": "100 Demo Avenue",
                        "city": "New York",
                        "country": "US",
                    },
                    "note": "Seeded example of the order lifecycle; no real payment or parcel.",
                    "shipping_method": ShippingMethod.objects.get(name="Standard delivery"),
                    "carrier": "Demo Carrier" if status in ("shipped", "completed") else "",
                    "tracking_number": "DEMO-TRACK-001"
                    if status in ("shipped", "completed")
                    else "",
                },
            )
            OrderItem.objects.update_or_create(
                order=order,
                sku="FO-TOTE-04",
                defaults={
                    "product": Product.objects.get(slug="weekend-tote"),
                    "product_name": "Weekend Tote",
                    "quantity": 1,
                    "unit_price": Decimal("11200000"),
                    "line_total": Decimal("11200000"),
                },
            )
            Invoice.objects.get_or_create(
                order=order, defaults={"number": f"INV-DEMO-{status.upper()}-001"}
            )
            OrderEvent.objects.get_or_create(
                order=order,
                status=status,
                defaults={"actor": agent, "note": "Seeded lifecycle example."},
            )
        child, _ = CmsSection.objects.get_or_create(
            page=page, parent=section, slug="care-tips", defaults={"name": "Care tips", "order": 30}
        )
        CmsField.objects.update_or_create(
            section=child,
            slug="tips",
            defaults={
                "name": "Care tips",
                "field_type": "text",
                "multiple": True,
                "values": {"en-us": ["Wash gently", "Air dry", "Repair and reuse"]},
            },
        )
        for slug, kind, url in (
            (
                "film",
                "video",
                "https://interactive-examples.mdn.mozilla.net/media/cc0-videos/flower.mp4",
            ),
            (
                "audio",
                "audio",
                "https://interactive-examples.mdn.mozilla.net/media/cc0-audio/t-rex-roar.mp3",
            ),
        ):
            CmsField.objects.update_or_create(
                section=section,
                slug=slug,
                defaults={
                    "name": slug.title(),
                    "field_type": kind,
                    "values": {
                        "en-us": {"url": url, "title": "Open sample media", "alt": "", "meta": {}}
                    },
                },
            )

        # Exercise the package archive service rather than inventing a checkpoint.
        from apps.wallet.balances import archive_all

        archive_all(force=True)
