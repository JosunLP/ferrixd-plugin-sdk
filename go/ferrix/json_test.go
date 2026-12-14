package ferrix

import "testing"

func TestJSON(t *testing.T) {
	j := Json(`{ "x": {"text": 1}, "text" : "a\"b\u00fc\ud83d\ude00", "n": null, "arr": ["p", 2] }`)
	if s := j.Get("text").Str(""); s != "a\"bü\U0001F600" {
		t.Fatalf("got %q", s)
	}
	if !j.Get("n").IsNull() || j.Get("arr").Len() != 2 || j.Get("arr").At(0).Str("") != "p" {
		t.Fatal("bad")
	}
	if Quote("a\"\n\x01") != `"a\"\n\u0001"` {
		t.Fatal(Quote("a\"\n\x01"))
	}
}
