/*
/// Module: marketplace
module marketplace::marketplace;
*/

// For Move coding conventions, see
// https://docs.sui.io/concepts/sui-move-concepts/conventions


module marketplace::simple_mart {
    use sui::object::{Self, UID, ID};
    use sui::transfer;
    use sui::tx_context::{Self, TxContext};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use sui::event;

    const EInsufficientPayment: u64 = 0;
    const ENotSeller: u64 = 1;
    const EInvalidPrice: u64 = 2;

    public struct NFT has key, store {
        id: UID,
        name: vector<u8>,
        description: vector<u8>,
        url: vector<u8>,
    }

    public struct Listing has key {
        id: UID,
        price: u64,
        seller: address,
        item: NFT,
    }

    public struct MarketplaceStats has key {
        id: UID,
        total_listings: u64,
        total_sales: u64,
        total_volume: u64,
    }

    public struct NFTMinted has copy, drop { nft_id: ID, creator: address, name: vector<u8> }
    public struct ItemListed has copy, drop { listing_id: ID, nft_id: ID, seller: address, price: u64 }
    public struct ItemSold has copy, drop { listing_id: ID, nft_id: ID, seller: address, buyer: address, price: u64 }
    public struct ItemDelisted has copy, drop { listing_id: ID, nft_id: ID, seller: address }

    fun init(ctx: &mut TxContext) {
        transfer::share_object(MarketplaceStats {
            id: object::new(ctx),
            total_listings: 0,
            total_sales: 0,
            total_volume: 0,
        });
    }

    public entry fun mint_nft(name: vector<u8>, description: vector<u8>, url: vector<u8>, ctx: &mut TxContext) {
        let nft = NFT { id: object::new(ctx), name, description, url };
        event::emit(NFTMinted { nft_id: object::id(&nft), creator: tx_context::sender(ctx), name: nft.name });
        transfer::transfer(nft, tx_context::sender(ctx));
    }

    public entry fun list_for_sale(nft: NFT, price: u64, stats: &mut MarketplaceStats, ctx: &mut TxContext) {
        assert!(price > 0, EInvalidPrice);
        let nft_id = object::id(&nft);
        let seller = tx_context::sender(ctx);
        let listing = Listing { id: object::new(ctx), price, seller, item: nft };
        event::emit(ItemListed { listing_id: object::id(&listing), nft_id, seller, price });
        stats.total_listings = stats.total_listings + 1;
        transfer::share_object(listing);
    }

    public entry fun buy(listing: Listing, mut payment: Coin<SUI>, stats: &mut MarketplaceStats, ctx: &mut TxContext) {
        let price = listing.price;
        let seller = listing.seller;
        assert!(coin::value(&payment) >= price, EInsufficientPayment);

        let Listing { id: listing_id_uid, price: _, seller: _, item: nft } = listing;
        let listing_id = object::uid_to_inner(&listing_id_uid);
        let nft_id = object::id(&nft);
        let buyer = tx_context::sender(ctx);

        let payment_coin = coin::split(&mut payment, price, ctx);
        transfer::public_transfer(payment_coin, seller);

        if (coin::value(&payment) > 0) { transfer::public_transfer(payment, buyer); }
        else { coin::destroy_zero(payment); };

        transfer::transfer(nft, buyer);
        stats.total_sales = stats.total_sales + 1;
        stats.total_volume = stats.total_volume + price;
        if (stats.total_listings > 0) { stats.total_listings = stats.total_listings - 1; };

        event::emit(ItemSold { listing_id, nft_id, seller, buyer, price });
        object::delete(listing_id_uid);
    }

    public entry fun delist(listing: Listing, stats: &mut MarketplaceStats, ctx: &mut TxContext) {
        assert!(tx_context::sender(ctx) == listing.seller, ENotSeller);
        let Listing { id: listing_id_uid, price: _, seller, item: nft } = listing;
        event::emit(ItemDelisted { listing_id: object::uid_to_inner(&listing_id_uid), nft_id: object::id(&nft), seller });
        if (stats.total_listings > 0) { stats.total_listings = stats.total_listings - 1; };
        transfer::transfer(nft, seller);
        object::delete(listing_id_uid);
    }

    public fun get_listing_price(listing: &Listing): u64 { listing.price }
    public fun get_listing_seller(listing: &Listing): address { listing.seller }
    public fun get_nft_name(nft: &NFT): vector<u8> { nft.name }
    public fun get_total_sales(stats: &MarketplaceStats): u64 { stats.total_sales }
    public fun get_total_volume(stats: &MarketplaceStats): u64 { stats.total_volume }
    public fun get_total_listings(stats: &MarketplaceStats): u64 { stats.total_listings }

    #[test_only]
    public fun init_for_testing(ctx: &mut TxContext) {
        init(ctx);
    }
}



