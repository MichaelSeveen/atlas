package identity

import (
	"strings"

	"golang.org/x/text/cases"
	"golang.org/x/text/unicode/norm"
)

// normalizeOrganizationName returns the name in NFKC, case-folded, with each run
// of white space made one space, so that two spellings of one name compare
// equal. It does not compute the confusable skeleton: the caller supplies that
// one, because no operation creates an organization yet. Persistence refuses a
// collision of either form on its own.
func normalizeOrganizationName(displayName string) string {
	normalized := norm.NFKC.String(strings.TrimSpace(displayName))
	normalized = cases.Fold().String(normalized)
	return strings.Join(strings.Fields(normalized), " ")
}
