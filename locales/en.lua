local Translations = {
    error = {
        negative = 'Trying to sell a negative amount?',
        no_melt = 'You didn\'t give me anything to melt...',
        no_items = 'Not enough items',
        inventory_full = 'No room for %{value}. Come back for the rest when you have space',
        too_far = 'You need to be at the counter',
        already_melting = 'I\'m still melting your last batch',
        nothing_ready = 'Nothing is ready for pickup yet',
    },
    success = {
        sold = 'You have sold %{value} x %{value2} for $%{value3}',
        items_received = 'You received %{value} x %{value2}',
    },
    info = {
        title = 'Pawn Shop',
        subject = 'Melting Items',
        message = 'We finished melting your items. You can come pick them up at any time.',
        open_pawn = 'Open the Pawn Shop',
        sell = 'Sell Items',
        sell_pawn = 'Sell Items To The Pawn Shop',
        melt = 'Melt Items',
        melt_pawn = 'Open the Melting Shop',
        melt_pickup = 'Pickup Melted Items',
        pawn_closed = 'Pawnshop is closed. Come back between %{value}:00 - %{value2}:59',
        sell_items = 'Selling Price $%{value}',
        melt_item = 'Melt %{value}',
        max = 'Max Amount %{value}',
        submit = 'Melt',
        melt_wait = 'Give me %{value} minutes and I\'ll have your stuff melted',
        melting = 'Melting %{value} x %{value2}',
        ready_in = 'Ready in %{value}',
        ready = 'Ready for pickup',
        nothing_to_sell = 'You have nothing I buy',
        nothing_to_melt = 'You have nothing I melt',
        per_item = '%{value} per item',
    },
}

Lang = Lang or Locale:new({
    phrases = Translations,
    warnOnMissing = true
})
