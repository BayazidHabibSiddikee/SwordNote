from pathlib import Path
import os
from playwright.sync_api import sync_playwright
root=Path(__file__).parent
with sync_playwright() as p:
 browser=p.chromium.launch(executable_path=os.environ.get('CHROME_HEADLESS_PATH'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage'])
 page=browser.new_page(viewport={'width':390,'height':844},device_scale_factor=1)
 errors=[]
 page.on('pageerror',lambda e:errors.append(str(e)))
 page.goto((root/'SwordNote-UX-Prototype.html').as_uri())
 page.locator('#home-screen').wait_for(state='visible')
 page.screenshot(path=str(root/'01-home.png'),full_page=True)
 page.locator('#home-screen button:has-text("Text to visualize")').click()
 page.locator('#visualize-screen').wait_for(state='visible')
 page.screenshot(path=str(root/'02-text-visualize.png'),full_page=True)
 page.locator('#visualize-button').click()
 page.locator('#physics-screen').wait_for(state='visible')
 assert page.locator('#range-value').text_content()=='35.32'
 page.screenshot(path=str(root/'03-physics.png'),full_page=True)
 page.locator('#physics-screen .back').click()
 page.locator('[data-example="N2 + 3H2 -> 2NH3"]').click()
 page.locator('#visualize-button').click()
 page.locator('#chemistry-screen').wait_for(state='visible')
 page.screenshot(path=str(root/'04-chemistry.png'),full_page=True)
 page.locator('#chemistry-screen .back').click()
 page.locator('[data-example="y = x²"]').click()
 page.locator('#visualize-button').click()
 page.locator('#graph-screen').wait_for(state='visible')
 page.screenshot(path=str(root/'05-graph.png'),full_page=True)
 page.locator('.nav [data-go="notes"]').click()
 page.locator('#notes-screen').wait_for(state='visible')
 page.screenshot(path=str(root/'07-notes.png'),full_page=True)
 page.locator('#note-search').fill('not a note')
 assert page.locator('#note-empty').is_visible()
 page.locator('#note-search').fill('')
 page.locator('#notes-screen .note').first.click()
 page.locator('#canvas-screen').wait_for(state='visible')
 page.screenshot(path=str(root/'06-canvas.png'),full_page=True)
 page.locator('#from-note').click()
 assert page.locator('#prompt').input_value()=='Projectile at 20 m/s at 30°'
 # All navigation checks at narrow mobile dimensions.
 page.set_viewport_size({'width':360,'height':760})
 for v in ['home','notes','canvas','visualize','physics','chemistry','graph','settings','onboarding']:
  page.evaluate('(name)=>go(name)',v)
  assert page.evaluate('document.documentElement.scrollWidth<=window.innerWidth'),v
  assert page.locator(f'#{v}-screen').is_visible()
 page.set_viewport_size({'width':390,'height':844})
 page.evaluate("go('settings')")
 page.screenshot(path=str(root/'08-settings.png'),full_page=True)
 page.evaluate("go('onboarding')")
 page.screenshot(path=str(root/'09-onboarding.png'),full_page=True)
 page.set_viewport_size({'width':1280,'height':900})
 page.evaluate("go('home')")
 page.screenshot(path=str(root/'desktop-review.png'),full_page=True)
 assert not errors,errors
 print('PASS nine screens, note search/empty state, typed prompt flow, note handoff, range readout, 360 px mobile overflow, and desktop review. No JS exceptions.')
 browser.close()
