#[test_only]
module counter::counter_tests;

#[error(code = 0)]
const ENotImplemented: vector<u8> = b"Not Implemented";

#[test, expected_failure(abort_code = ::counter::counter_tests::ENotImplemented)]
fun test_counter_fail() {
    abort ENotImplemented
}
