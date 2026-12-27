#[test_only]
module onchain::onchain_tests;

#[error(code = 0)]
const ENotImplemented: vector<u8> = b"Not Implemented";

#[test, expected_failure(abort_code = ::onchain::onchain_tests::ENotImplemented)]
fun test_onchain_fail() {
    abort ENotImplemented
}
