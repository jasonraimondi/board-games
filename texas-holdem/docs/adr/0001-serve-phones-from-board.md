# Serve phones from Board on the home network

Guests must be able to scan one table code with an ordinary phone browser and play without internet access, another computer or a phone app. A private Godot app on Board serves the phone page and makes all game decisions. Scanning pairs a browser to a seat at one table. Reconnecting recovers that seat. The game decides which cards and actions that seat may receive. The public view receives only revealed cards: shared cards, every winner’s two cards once the hand ends, and any other cards whose owner agreed on their phone to show them.

## Family-only exception

The private family debug build may serve cards over plain HTTP on a trusted home LAN. Board’s offline symbol test worked, but its Android Keystore rejected both signing-key experiments. Transport protection is deferred, not silently disabled on connection failure. This is a separate build with its own table URLs and cookies, not a fallback from a secure service.

HTTP does not prevent someone on the network from reading or modifying traffic, including cards and seat credentials. Warn players on Board and phone. Bind only a private address, never forward the port, and do not distribute this build.

For wider use, require HTTPS with an offline-resolvable local address and a publicly trusted certificate, without changing phone trust. Confirm renewal, protected keys and cold offline connections before wider use.
