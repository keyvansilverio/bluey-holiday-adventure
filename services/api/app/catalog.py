from app.schemas import (
    CatalogResponse,
    CollectibleTypeItem,
    EpisodeCatalogItem,
    HatCatalogItem,
    LocationCatalogItem,
    MinigameCatalogItem,
    StickerCatalogItem,
)


def get_catalog() -> CatalogResponse:
    """Return full static metadata aligned with game/data/game_catalog.json."""
    return CatalogResponse(
        episodes=[
            EpisodeCatalogItem(
                id="ep1_holidays",
                number=1,
                title_pt="Férias!",
                title_en="Holidays!",
                location_id="heeler_house",
                unlocked_minigame="keepy_uppy",
                map_piece_id="bandit",
                playable=True,
            ),
            EpisodeCatalogItem(
                id="ep2_rescue",
                number=2,
                title_pt="Resgate",
                title_en="Rescue",
                location_id="playground",
                unlocked_minigame="ground_is_lava",
                map_piece_id="stripe",
                playable=False,
            ),
            EpisodeCatalogItem(
                id="ep3_chattermax",
                number=3,
                title_pt="Chattermax!",
                title_en="Chattermax!",
                location_id="creek",
                unlocked_minigame="chattermax_chase",
                map_piece_id="rad",
                playable=False,
            ),
            EpisodeCatalogItem(
                id="ep4_treasure",
                number=4,
                title_pt="Tesouro",
                title_en="Treasure",
                location_id="beach",
                unlocked_minigame="magic_xylophone",
                map_piece_id=None,
                playable=False,
            ),
        ],
        locations=[
            LocationCatalogItem(
                id="heeler_house",
                name_pt="Casa dos Heeler",
                name_en="Heeler House",
                initially_unlocked=True,
                collectible_targets={"books": 3, "toys": 3, "nature": 3, "popsicles": 3},
            ),
            LocationCatalogItem(
                id="playground",
                name_pt="Parquinho",
                name_en="Playground",
                initially_unlocked=False,
                collectible_targets={"books": 3, "toys": 3, "nature": 3, "popsicles": 3},
            ),
            LocationCatalogItem(
                id="backyard",
                name_pt="Quintal",
                name_en="Backyard",
                initially_unlocked=True,
                collectible_targets={"books": 3, "toys": 3, "nature": 3, "popsicles": 3},
            ),
            LocationCatalogItem(
                id="creek",
                name_pt="Riacho",
                name_en="The Creek",
                initially_unlocked=False,
                collectible_targets={"books": 3, "toys": 3, "nature": 3, "popsicles": 3},
            ),
            LocationCatalogItem(
                id="beach",
                name_pt="Praia",
                name_en="The Beach",
                initially_unlocked=False,
                collectible_targets={"books": 3, "toys": 3, "nature": 3, "popsicles": 3},
            ),
        ],
        minigames=[
            MinigameCatalogItem(
                id="keepy_uppy",
                name_pt="Keepy Uppy",
                name_en="Keepy Uppy",
                episode_id="ep1_holidays",
            ),
            MinigameCatalogItem(
                id="ground_is_lava",
                name_pt="O Chão é Lava",
                name_en="The Ground is Lava",
                episode_id="ep2_rescue",
            ),
            MinigameCatalogItem(
                id="chattermax_chase",
                name_pt="Caça ao Chattermax",
                name_en="Chattermax Chase",
                episode_id="ep3_chattermax",
            ),
            MinigameCatalogItem(
                id="magic_xylophone",
                name_pt="Xilofone Mágico",
                name_en="Magic Xylophone",
                episode_id="ep4_treasure",
            ),
        ],
        collectible_types=[
            CollectibleTypeItem(id="books", name_pt="Livros", name_en="Books"),
            CollectibleTypeItem(id="toys", name_pt="Brinquedos", name_en="Toys"),
            CollectibleTypeItem(id="nature", name_pt="Natureza", name_en="Nature"),
            CollectibleTypeItem(id="popsicles", name_pt="Picolés", name_en="Popsicles"),
        ],
        stickers=[
            StickerCatalogItem(
                id="balloon_red", name_pt="Balão Vermelho", name_en="Red Balloon", category="ep1"
            ),
            StickerCatalogItem(id="unicorn", name_pt="Unicórnio", name_en="Unicorn", category="top_border"),
            StickerCatalogItem(
                id="duck_rubber", name_pt="Patinho de Borracha", name_en="Rubber Ducky", category="ep1"
            ),
            StickerCatalogItem(
                id="lion_zoo", name_pt="Leão de Pelúcia", name_en="Plush Lion", category="ep1"
            ),
            StickerCatalogItem(id="penguin_zoo", name_pt="Pinguim", name_en="Penguin", category="ep1"),
            StickerCatalogItem(id="monkey_zoo", name_pt="Macaquinho", name_en="Monkey", category="ep1"),
            StickerCatalogItem(
                id="spider_zoo", name_pt="Aranha Peluda", name_en="Fuzzy Spider", category="ep1"
            ),
            StickerCatalogItem(
                id="bandit_80s", name_pt="Bandit Anos 80", name_en="80s Bandit", category="ep1"
            ),
            StickerCatalogItem(
                id="watermelon_rug", name_pt="Tapete Melancia", name_en="Watermelon Rug", category="house"
            ),
            StickerCatalogItem(
                id="poinciana_tree", name_pt="Árvore Poinciana", name_en="Poinciana Tree", category="backyard"
            ),
            StickerCatalogItem(
                id="fluffy_bunny", name_pt="Coelhinho Floppy", name_en="Floppy Bunny", category="top_border"
            ),
            StickerCatalogItem(id="chattermax", name_pt="Chattermax", name_en="Chattermax", category="ep3"),
            StickerCatalogItem(
                id="magic_xylophone", name_pt="Xilofone Mágico", name_en="Magic Xylophone", category="ep4"
            ),
            StickerCatalogItem(
                id="sand_castle", name_pt="Castelo de Areia", name_en="Sand Castle", category="beach"
            ),
            StickerCatalogItem(
                id="bluey_happy", name_pt="Bluey Feliz", name_en="Happy Bluey", category="family"
            ),
            StickerCatalogItem(
                id="bingo_happy", name_pt="Bingo Feliz", name_en="Happy Bingo", category="family"
            ),
        ],
        hats=[
            HatCatalogItem(id="none", name_pt="Sem Chapéu", name_en="No Hat"),
            HatCatalogItem(id="princess_tiara", name_pt="Coroa de Princesa", name_en="Princess Tiara"),
            HatCatalogItem(id="floral_hat", name_pt="Chapéu Floral", name_en="Floral Hat"),
            HatCatalogItem(id="wizard_cone", name_pt="Chapéu de Mago", name_en="Wizard Cone"),
            HatCatalogItem(id="camo_hat", name_pt="Chapéu Camuflado", name_en="Camo Hat"),
            HatCatalogItem(id="bonnet", name_pt="Touca de Bebê", name_en="Bonnet"),
        ],
    )
