#[test_only]
module marketplace::marketplace_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use marketplace::simple_mart::{Self, NFT, Listing, MarketplaceStats};

    const USER_A: address = @0xA;
    const USER_B: address = @0xB;

    #[test]
    fun test_user_a_lists_user_b_buys() {
        let mut scenario = ts::begin(USER_A);

        // === Setup: Initialize marketplace stats ===
        {
            simple_mart::init_for_testing(ts::ctx(&mut scenario));
        };

        // === Step 1: User A mints an NFT ===
        ts::next_tx(&mut scenario, USER_A);
        {
            simple_mart::mint_nft(
                b"Cool NFT",
                b"A very cool NFT for testing",
                b"https://example.com/nft.png",
                ts::ctx(&mut scenario)
            );
        };

        // === Step 2: User A lists the NFT for sale (price: 100 SUI) ===
        ts::next_tx(&mut scenario, USER_A);
        {
            let nft = ts::take_from_sender<NFT>(&scenario);
            let mut stats = ts::take_shared<MarketplaceStats>(&scenario);

            simple_mart::list_for_sale(
                nft,
                100, // price in MIST (smallest SUI unit)
                &mut stats,
                ts::ctx(&mut scenario)
            );

            ts::return_shared(stats);
        };

        // === Step 3: User B buys the NFT ===
        ts::next_tx(&mut scenario, USER_B);
        {
            let listing = ts::take_shared<Listing>(&scenario);
            let mut stats = ts::take_shared<MarketplaceStats>(&scenario);

            // Create payment coin for User B (150 SUI, more than needed to test change)
            let payment = coin::mint_for_testing<SUI>(150, ts::ctx(&mut scenario));

            simple_mart::buy(
                listing,
                payment,
                &mut stats,
                ts::ctx(&mut scenario)
            );

            ts::return_shared(stats);
        };

        // === Step 4: Verify User B now owns the NFT ===
        ts::next_tx(&mut scenario, USER_B);
        {
            let nft = ts::take_from_sender<NFT>(&scenario);
            assert!(simple_mart::get_nft_name(&nft) == b"Cool NFT", 0);
            ts::return_to_sender(&scenario, nft);

            // User B should also have change (50 SUI)
            let change = ts::take_from_sender<Coin<SUI>>(&scenario);
            assert!(coin::value(&change) == 50, 1);
            ts::return_to_sender(&scenario, change);
        };

        // === Step 5: Verify User A received payment ===
        ts::next_tx(&mut scenario, USER_A);
        {
            let payment_received = ts::take_from_sender<Coin<SUI>>(&scenario);
            assert!(coin::value(&payment_received) == 100, 2);
            ts::return_to_sender(&scenario, payment_received);
        };

        // === Step 6: Verify marketplace stats ===
        ts::next_tx(&mut scenario, USER_A);
        {
            let stats = ts::take_shared<MarketplaceStats>(&scenario);
            assert!(simple_mart::get_total_sales(&stats) == 1, 3);
            assert!(simple_mart::get_total_volume(&stats) == 100, 4);
            ts::return_shared(stats);
        };

        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = simple_mart::EInsufficientPayment)]
    fun test_buy_insufficient_payment() {
        let mut scenario = ts::begin(USER_A);

        // Setup
        {
            simple_mart::init_for_testing(ts::ctx(&mut scenario));
        };

        // User A mints and lists NFT for 100 SUI
        ts::next_tx(&mut scenario, USER_A);
        {
            simple_mart::mint_nft(b"NFT", b"desc", b"url", ts::ctx(&mut scenario));
        };

        ts::next_tx(&mut scenario, USER_A);
        {
            let nft = ts::take_from_sender<NFT>(&scenario);
            let mut stats = ts::take_shared<MarketplaceStats>(&scenario);
            simple_mart::list_for_sale(nft, 100, &mut stats, ts::ctx(&mut scenario));
            ts::return_shared(stats);
        };

        // User B tries to buy with only 50 SUI (should fail)
        ts::next_tx(&mut scenario, USER_B);
        {
            let listing = ts::take_shared<Listing>(&scenario);
            let mut stats = ts::take_shared<MarketplaceStats>(&scenario);
            let payment = coin::mint_for_testing<SUI>(50, ts::ctx(&mut scenario)); // Not enough!

            simple_mart::buy(listing, payment, &mut stats, ts::ctx(&mut scenario));

            ts::return_shared(stats);
        };

        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = simple_mart::ENotSeller)]
    fun test_delist_not_seller() {
        let mut scenario = ts::begin(USER_A);

        // Setup
        {
            simple_mart::init_for_testing(ts::ctx(&mut scenario));
        };

        // User A mints and lists NFT
        ts::next_tx(&mut scenario, USER_A);
        {
            simple_mart::mint_nft(b"NFT", b"desc", b"url", ts::ctx(&mut scenario));
        };

        ts::next_tx(&mut scenario, USER_A);
        {
            let nft = ts::take_from_sender<NFT>(&scenario);
            let mut stats = ts::take_shared<MarketplaceStats>(&scenario);
            simple_mart::list_for_sale(nft, 100, &mut stats, ts::ctx(&mut scenario));
            ts::return_shared(stats);
        };

        // User B tries to delist (should fail - not the seller)
        ts::next_tx(&mut scenario, USER_B);
        {
            let listing = ts::take_shared<Listing>(&scenario);
            let mut stats = ts::take_shared<MarketplaceStats>(&scenario);

            simple_mart::delist(listing, &mut stats, ts::ctx(&mut scenario));

            ts::return_shared(stats);
        };

        ts::end(scenario);
    }
}
