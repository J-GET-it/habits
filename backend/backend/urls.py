from django.contrib import admin
from django.urls import include, path, re_path
from django.conf import settings

from api.views import serve_protected_media

urlpatterns = [
    path('', include('main.urls')),
    path('admin/', admin.site.urls),
    path('api/', include('api.urls')),
    path("auth/", include('user.urls', namespace='user')),
    # Медиа только для владельца (и в DEBUG, и в проде через nginx proxy)
    re_path(r'^media/(?P<path>.*)$', serve_protected_media),
]
