```php
'cache' => [
    'frontend' => [
        'default' => [
            'backend' => 'Cm_Cache_Backend_Redis',
            'backend_options' => [
                'server' => 'redis',
                'database' => '0',
                'password' => '*** redacted ***'
            ]
        ],
        'page_cache' => [
            'backend' => 'Cm_Cache_Backend_Redis',
            'backend_options' => [
                'server' => 'redis',
                'database' => '1',
                'password' => '*** redacted ***'
            ]
        ]
    ]
],
'session' => [
    'save' => 'redis',
    'redis' => [
        'host' => 'redis',
        'database' => '2',
        'password' => '*** redacted ***'
    ]
],
'system' => [
    'default' => [
        'system' => [
            'full_page_cache' => [
                'caching_application' => '2'
            ]
        ]
    ]
]
```

