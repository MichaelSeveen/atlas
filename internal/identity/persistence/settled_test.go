package persistence

import (
	"errors"

	"github.com/MichaelSeveen/atlas/internal/identity"
)

// settled repeats call while the store answers that it gave up. With a second
// caller on the same rows the stores in this package can answer
// IDENTITY_UNAVAILABLE: some use up their three attempts at a transaction,
// the others meet a lock timeout that they do not retry. A caller is told to
// try again (503), so a test that races two calls does what a caller does.
// The identity rewrite (R4) replaces these stores with ones that wait for a
// row lock, and this file goes with the directory in R4-6.
func settled[T any](call func() (T, error)) (T, error) {
	var (
		result T
		err    error
	)
	for range 20 {
		result, err = call()
		if !errors.Is(err, identity.ErrIdentityUnavailable) {
			break
		}
	}
	return result, err
}
