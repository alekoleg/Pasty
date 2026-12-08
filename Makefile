.PHONY: build test run install clean icon

build:
	./Scripts/build-app.sh

test:
	swift test

run: build
	open build/Pasty.app

install: build
	-pkill -x Pasty
	rm -rf /Applications/Pasty.app
	cp -R build/Pasty.app /Applications/Pasty.app
	open /Applications/Pasty.app
	@echo "После установки выдайте Pasty Универсальный доступ заново: Системные настройки → Конфиденциальность и безопасность → Универсальный доступ."

icon:
	swift Scripts/make-icon.swift Resources/AppIcon.icns

clean:
	rm -rf build .build
