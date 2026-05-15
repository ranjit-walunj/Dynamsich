vcl 4.1;

import std;

backend default {
    .host = "nginx";
    .port = "8080";
}

sub vcl_recv {
    if (req.method == "PRI") {
        return (synth(405));
    }

    if (req.method == "PURGE") {
        if (client.ip != "127.0.0.1" && client.ip !~ local) {
            return (synth(405, "Not allowed"));
        }
        return (purge);
    }

    if (req.method != "GET" && req.method != "HEAD" && req.method != "PUT" &&
        req.method != "POST" && req.method != "TRACE" && req.method != "OPTIONS" &&
        req.method != "DELETE") {
        return (pipe);
    }

    if (req.method != "GET" && req.method != "HEAD") {
        return (pass);
    }

    if (req.url ~ "^/(customer|checkout|admin|securebackoffice|pma)") {
        return (pass);
    }

    if (req.http.Authorization || req.http.Cookie ~ "adminhtml|PHPSESSID|private_content_version|persistent_shopping_cart|form_key|mage-cache-sessid|mage-messages|customer_group|customer_logged_in") {
        return (pass);
    }

    set req.http.X-Forwarded-Proto = "https";
    unset req.http.Cookie;
    return (hash);
}

sub vcl_backend_response {
    if (beresp.status != 200 && beresp.status != 404) {
        set beresp.ttl = 0s;
        set beresp.uncacheable = true;
        return (deliver);
    }

    if (beresp.http.Cache-Control ~ "public" && beresp.http.Cache-Control ~ "s-maxage") {
        unset beresp.http.Set-Cookie;
    }

    if (beresp.http.Set-Cookie) {
        set beresp.ttl = 0s;
        set beresp.uncacheable = true;
        return (deliver);
    }

    if (beresp.http.Cache-Control ~ "private") {
        set beresp.ttl = 0s;
        set beresp.uncacheable = true;
        return (deliver);
    }

    set beresp.ttl = 2h;
    set beresp.grace = 3d;
    return (deliver);
}

sub vcl_deliver {
    if (obj.hits > 0) {
        set resp.http.X-Varnish-Cache = "HIT";
    } else {
        set resp.http.X-Varnish-Cache = "MISS";
    }
    set resp.http.X-Magento-Cache-Debug = resp.http.X-Varnish-Cache;
    unset resp.http.X-Varnish;
    unset resp.http.Via;
}

acl local {
    "localhost";
    "127.0.0.1";
    "172.16.0.0"/12;
    "192.168.0.0"/16;
    "10.0.0.0"/8;
}
