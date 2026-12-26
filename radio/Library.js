.pragma library

function station(name, url, favorite, country) {
    if (typeof name !== "string" || typeof url !== "string") return null
    name = name.trim()
    url = url.trim()
    // Direct streams only. Never accept a path, embedded login or shell command.
    const match = /^https?:\/\/([a-z0-9](?:[a-z0-9.-]*[a-z0-9])?|\[[a-f0-9:]+\])(?::([0-9]{1,5}))?(?:[/?][^\s\\#]*)?$/i.exec(url)
    if (!name || name.length > 80 || url.length > 2048 || !match ||
        (match[2] && (+match[2] < 1 || +match[2] > 65535))) return null
    return {name: name, url: url, favorite: favorite === true, country: countryOf({name, url, country})}
}

function decode(raw) {
    const rows = JSON.parse(raw)
    if (!Array.isArray(rows)) throw Error("Invalid library")
    return rows.map(row => {
        if (row.unavailable === true && row.url === "" && typeof row.name === "string" &&
                row.name.trim() && row.name.length <= 80)
            return {name: row.name, url: "", favorite: row.favorite === true, country: countryOf(row), unavailable: true}
        const item = station(row.name, row.url, row.favorite, row.country)
        if (!item) throw Error("Invalid station")
        if (Number.isSafeInteger(row.rank) && row.rank >= 0) item.rank = row.rank
        return item
    })
}

function matches(item, query, favorites) {
    return (!favorites || item.favorite) &&
        item.name.toLowerCase().includes(query.trim().toLowerCase())
}

// Sources and verification notes are in README.md. An empty URL is a
// deliberately unavailable preset, never a request to the broadcaster.
const starters = [
    ["France Inter", "https://icecast.radiofrance.fr/franceinter-midfi.mp3?id=openapi"],
    ["France Culture", "https://icecast.radiofrance.fr/franceculture-lofi.mp3?id=openapi"],
    ["France Info", "https://icecast.radiofrance.fr/franceinfo-midfi.mp3?id=openapi"],
    ["FIP", "https://icecast.radiofrance.fr/fip-midfi.mp3?id=openapi"],
    ["Radio Nova", "https://novazz.ice.infomaniak.ch/novazz-128.mp3"],
    ["FM4", "https://orf-live.ors-shoutcast.at/fm4-q1a"],
    ["\u00d61", "https://orf-live.ors-shoutcast.at/oe1-q1a"],
    ["\u00d63", "https://orf-live.ors-shoutcast.at/oe3-q1a"],
    ["Radio Wien", "https://orf-live.ors-shoutcast.at/wie-q1a"],
    ["BBC World Service", ""]
]

const countries = ["France", "Austria", "Greece", "Other"]
// Published by the station's player and LIVE24. HEAD currently returns
// 404. Expose the address for manual verification only in Manage stations.
function editorUrl(row) {
    return row.unavailable && row.name === "Athens Voice 102.5" ?
        "https://stream.radiojar.com/u52ufw1qayduv" : row.url
}
const greek = [
    ["ERT First Programme", "https://radiostreaming.ert.gr/ert-proto"],
    ["ERT Second Programme", "https://radiostreaming.ert.gr/ert-deftero"],
    ["ERT Third Programme", "https://radiostreaming.ert.gr/ert-trito"],
    ["Kosmos 93.6", "https://radiostreaming.ert.gr/ert-kosmos"],
    ["ERA Sport", "https://radiostreaming.ert.gr/ert-erasport"],
    ["SKAI 100.3", "https://skai.live24.gr/skai1003"],
    ["Melodia 99.2", "https://stream.rcs.revma.com/zmmwrmft4c3vv"],
    ["Derti 98.6", "https://derti.live24.gr/derty1000"],
    ["Athens Voice 102.5", ""],
    ["En Lefko 87.7", "https://stream.rcs.revma.com/trm75ret4c3vv"],
    ["Pepper 96.6", "https://netradio.live24.gr/pepper9660"],
    ["Rock FM 96.9", "https://stream.rcs.revma.com/sm9b1svehkcwv"]
]

function countryOf(row) {
    if (countries.includes(row.country)) return row.country
    const match = pair => pair[0].toLowerCase() === row.name.toLowerCase() ||
                           (row.url && pair[1] === row.url)
    if (greek.some(match)) return "Greece"
    const i = starters.findIndex(match)
    return i < 0 || i === 9 ? "Other" : i < 5 ? "France" : "Austria"
}

function addStarters(existing, version) {
    const rows = existing.slice()
    const presets = version >= 2 ? [] : version === 1 ? greek : starters.concat(greek)
    for (const [name, url] of presets) {
        if (rows.some(s => s.name.toLowerCase() === name.toLowerCase() ||
                           (url && s.url === url))) continue
        rows.push({name, url, favorite: false, unavailable: !url, country: countryOf({name, url})})
    }
    return rows
}

// The array preserves library order. Ranks preserve independent favorite order.
function portable(stations) {
    const rows = stations.filter(s => s.url).map(s => ({
        name:s.name, url:s.url, country:s.country, favorite:s.favorite,
        rank:s.rank ?? stations.indexOf(s)
    }))
    rows.slice().sort((a,b) => a.rank-b.rank).forEach((row,i) => row.rank = i)
    return rows
}

function preview(existing, rows) {
    const names = new Set(existing.map(s => s.name.trim().toLowerCase()))
    const urlKey = url => url.replace(/^https?:\/\/[^/ ?]+/i, host => host.toLowerCase()).replace(/^(https?:\/\/[^/?]+)\/$/, "$1")
    const urls = new Set(existing.map(s => urlKey(s.url)))
    const additions = [], lines = []
    for (const row of rows) {
        const item = station(row.name, row.url, row.favorite, row.country)
        if (!item) throw Error("Invalid station")
        const key = item.name.toLowerCase(), url = urlKey(item.url)
        const conflict = names.has(key) || urls.has(url)
        lines.push((conflict ? "Skip duplicate  " : "Add  ") + item.name + "  /  " + item.country + "\n" + item.url)
        if (conflict) continue
        names.add(key)
        urls.add(url)
        item.rank = row.rank
        additions.push(item)
    }
    additions.slice().sort((a,b) => a.rank-b.rank).forEach((row,i) => row.rank = existing.length+i)
    return {additions, lines}
}
