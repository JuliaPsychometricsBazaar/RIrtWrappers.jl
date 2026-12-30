using RIrtWrappers: require_mirtcat

@testset "mirtCAT round trip" for fitter in mirt_dich_fits
    bank, _, _ = fitter(dich_df; fit_options...)
    model = require_mirtcat().prepare_item_bank_params(bank)
    check_probabilities(bank, model)
end
