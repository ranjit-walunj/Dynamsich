vcl 4.1;

# Magento 2 Varnish Configuration
# HTTP caching layer - Cache busting & page acceleration

import std;

# =============================================================================
# BACKEND CONFIGURATION
# =============================================================================

backend default {
    .host = "nginx";
    .port = "8080";
    .connect_timeout = 5s;
    .first_byte_timeout = 10s;
    .between_bytes_timeout = 5s;
}

# =============================================================================
# ACL - Access Control Lists
# =============================================================================

acl purge {
    "localhost";
    "127.0.0.1";
    "172.28.0.0/16";
}

# =============================================================================
# INITIALIZATION
# =============================================================================

sub vcl_init {
    # Cache sizing: 128MB for t2.micro constraint
}

# =============================================================================
# RECEIVE - Initial request processing
# =============================================================================

sub vcl_recv {
    # Remove port from Host header
    set req.http.Host = regsub(req.http.Host, ":[0-9]+", "");

    # Purge method (cache invalidation)
    if (req.method == "PURGE") {
        if (!client.ip ~ purge) {
            return (synth(403, "Not allowed"));
        }
        return (purge);
    }

    # Only cache GET and HEAD methods
    if (req.method != "GET" && req.method != "HEAD") {
        return (pass);
    }

    # Pass authenticated requests
    if (req.http.Authorization || req.http.Cookie ~ "admin_") {
        return (pass);
    }

    # Skip caching for Magento admin
    if (req.url ~ "^/admin" || req.url ~ "^/checkout") {
        return (pass);
    }

    # Skip caching for API requests
    if (req.url ~ "^/api/") {
        return (pass);
    }

    # Pass non-cacheable requests
    if (req.url ~ "\?.*=.*" && req.url !~ "\?utm_") {
        return (pass);
    }

    # Remove tracking parameters
    set req.url = regsuball(req.url, "(\?|&)(utm_[^=]+|gclid|mc_[^=]+|fbclid)=[^&]+", "");
    set req.url = regsub(req.url, "(\?|&)$", "");

    # Normalize query string
    if (req.url ~ "^([^?]*)\?$") {
        set req.url = regsuball(req.url, "\?$", "");
    }

    # Cache static files
    if (req.url ~ "^/(static|media|pub)/" ) {
        return (hash);
    }

    # Default: proceed with caching
    return (hash);
}

# =============================================================================
# HASH - Cache key generation
# =============================================================================

sub vcl_hash {
    hash_data(req.url);
    if (req.http.host) {
        hash_data(req.http.host);
    } else {
        hash_data(server.ip);
    }
    
    # Vary cache by device type
    if (req.http.User-Agent ~ "(?i)iphone|android|mobile") {
        hash_data("mobile");
    } else {
        hash_data("desktop");
    }
    
    return (lookup);
}

# =============================================================================
# BACKEND RESPONSE - Response from PHP/Magento
# =============================================================================

sub vcl_backend_response {
    # Don't cache if backend is unhealthy
    if (beresp.status >= 500 && beresp.status < 600) {
        set beresp.ttl = 1m;
        return (deliver);
    }

    # Honor Cache-Control headers
    if (beresp.http.Cache-Control ~ "no-cache|no-store|private") {
        set beresp.uncacheable = true;
        return (deliver);
    }

    # Cache static content for 24 hours
    if (beresp.http.Content-Type ~ "text/css|application/javascript|image/|font/") {
        set beresp.ttl = 24h;
        set beresp.http.Cache-Control = "public, max-age=86400, immutable";
    }

    # Cache HTML pages for 1 hour
    if (beresp.http.Content-Type ~ "text/html") {
        set beresp.ttl = 1h;
        set beresp.http.Cache-Control = "public, max-age=3600";
    }

    # Cache API responses for 5 minutes
    if (beresp.http.Content-Type ~ "application/json") {
        set beresp.ttl = 5m;
        set beresp.http.Cache-Control = "public, max-age=300";
    }

    # Cache everything else for 10 minutes
    if (!beresp.http.Cache-Control && !beresp.http.Expires) {
        set beresp.ttl = 10m;
    }

    # Allow grace for stale content during backend failures
    set beresp.grace = 24h;

    # Add X-Cache header
    set beresp.http.X-Cached = "true";

    return (deliver);
}

# =============================================================================
# DELIVER - Response to client
# =============================================================================

sub vcl_deliver {
    # Add cache status header
    if (obj.hits > 0) {
        set resp.http.X-Cache = "HIT";
        set resp.http.X-Cache-Hits = obj.hits;
    } else {
        set resp.http.X-Cache = "MISS";
    }

    # Remove sensitive headers
    unset resp.http.Server;
    unset resp.http.X-Powered-By;
    unset resp.http.X-Varnish;

    return (deliver);
}

# =============================================================================
# SYNTHETIC - Generated responses
# =============================================================================

sub vcl_synth {
    set resp.http.Content-Type = "text/html; charset=utf-8";
    
    if (resp.status == 403) {
        set resp.body = "Access Denied";
    }
    
    if (resp.status == 404) {
        set resp.body = "Not Found";
    }

    return (deliver);
}

# =============================================================================
# ERROR - Backend errors
# =============================================================================

sub vcl_backend_error {
    # Serve stale content if backend is down
    if (bereq.uncacheable) {
        return (deliver);
    }

    set beresp.status = 503;
    set beresp.body = "Service Unavailable";

    return (deliver);
}
