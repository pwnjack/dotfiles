// The on-screen keyboard's letters, one line per xkb layout code. A layout the
// table does not have shows the US letters; adding one is one line. The number
// row and the symbols page are the same for all of them.
export const LAYOUTS = {
    us: ["qwertyuiop", "asdfghjkl", "zxcvbnm"],
    it: ["qwertyuiopè", "asdfghjklòà", "zxcvbnmùì"],
};
export const NUMBERS = "1234567890";
export const SYMBOLS = ["@#€&_-+()/'", "*\"\\:;!?%=[]", "{}<>^~|`.,$"];
