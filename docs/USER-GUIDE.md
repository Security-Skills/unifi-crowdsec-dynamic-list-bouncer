# Step-by-Step Setup Guide

This guide is written for someone who is not very experienced with Linux or UniFi. Follow the steps in order. If something does not work, check the Troubleshooting section at the end.

## What you will end up with

- CrowdSec decisions (blocked IPs) automatically downloaded
- Those IPs served as simple text files on your Cloud Key or gateway
- UniFi Dynamic Network Lists that pull those files
- Firewall rules that use the lists to block traffic

---

## Before you start

You need:

- A UniFi Cloud Key Gen 2 (or Gen 2 Plus) **or** a UXG-Fiber
- UniFi Network version 11 or newer (Dynamic Network Lists require this)
- CrowdSec already installed and running somewhere (on the same device or another computer on your network)
- SSH access to the Cloud Key / gateway (you can turn this on in UniFi OS settings)

Have these ready:

- The IP address of your Cloud Key or gateway
- A CrowdSec bouncer API key (you will create one below)

---

## Step 1: Create a CrowdSec API key

1. SSH into the machine where CrowdSec is installed.
2. Run this command:

   ```bash
   sudo cscli bouncers add unifi-list-exporter
   ```

3. Copy the long key that is printed. Save it somewhere safe (a password manager or a text file on your computer). You will need it later.

---

## Step 2: Copy the project files to your UniFi device

1. On your computer, download the project (or clone it with git).
2. SSH into your Cloud Key or gateway.
3. Create a folder and copy the scripts into it:

   ```bash
   mkdir -p /data/crowdsec-lists
   ```

   Then use `scp` from your computer (or copy-paste the files) to put these into `/data/crowdsec-lists/`:

   - `export-crowdsec-lists.sh`
   - `serve-lists.sh`
   - `install-unifi-persistence.sh`

4. Make them executable:

   ```bash
   chmod +x /data/crowdsec-lists/*.sh
   ```

---

## Step 3: Save your CrowdSec API key

Still on the Cloud Key / gateway, run:

```bash
echo 'PASTE-YOUR-KEY-HERE' > /data/crowdsec-lists/api-key
chmod 600 /data/crowdsec-lists/api-key
```

Replace `PASTE-YOUR-KEY-HERE` with the key you created in Step 1.  
The `chmod 600` makes the file readable only by root.

---

## Step 4: Install the automatic startup script

From the folder that contains the scripts, run:

```bash
cd /data/crowdsec-lists
./install-unifi-persistence.sh
```

This creates a script that will run every time the device boots. It will:

- Install any missing tools (`curl`, `jq`, `python3`)
- Download the latest CrowdSec lists
- Check that the lists actually contain data (and try again if they are empty)
- Start a small web server so UniFi can download the lists

---

## Step 5: Test it manually (optional but recommended)

You can run the startup script right now without rebooting:

```bash
/data/on_boot.d/99-crowdsec-lists.sh
```

Wait about 30 seconds, then check that list files were created:

```bash
ls -l /data/crowdsec-lists/*.txt
```

You should see one or more files named like `crowdsec-v4-1.txt`.  
Open one to confirm it contains IP addresses:

```bash
head /data/crowdsec-lists/crowdsec-v4-1.txt
```

---

## Step 6: Confirm the web server is running

On the Cloud Key / gateway, run:

```bash
curl http://127.0.0.1:8081/crowdsec-v4-1.txt
```

You should see a list of IP addresses.  
From another computer on your network you can also try:

```bash
curl http://CLOUDKEY-IP:8081/crowdsec-v4-1.txt
```

(Replace `CLOUDKEY-IP` with the real IP address.)

---

## Step 7: Create the Dynamic Network List in UniFi

1. Open the UniFi Network application (or unifi.ui.com).
2. Go to **Networks** → **Network Lists**.
3. Click **Create New**.
4. Fill in:
   - **Name**: CrowdSec IPv4 (or any name you like)
   - **Type**: IP
   - **Source**: Dynamic
   - **URL**: `http://CLOUDKEY-IP:8081/crowdsec-v4-1.txt`
   - **Refresh interval**: 24 hours (or 48 / 72)
5. Save.

UniFi will download the list. After a short time the list should show a number of entries.

If you have more than one file (e.g. `crowdsec-v4-2.txt`), create another Dynamic Network List for each file.

---

## Step 8: Create a firewall policy that uses the list

1. In UniFi Network go to **Firewall** (or **Security** → **Firewall**).
2. Create a new policy.
3. Set:
   - **Action**: Block
   - **Source**: External (or the zone you want to protect against)
   - **Destination**: Internal (or your LAN zone)
   - Under source or destination matching, choose the Dynamic Network List you just created
4. Turn on **Logging** if you want to see blocked connections later.
5. Save the policy and make sure it is higher in the list than any “allow” rule that would match the same traffic.

---

## Step 9: Verify it is working

- In **Networks → Network Lists**, open your list and confirm it shows entries and a recent update time.
- In **Insights → Flows** or the **Logs** section, look for blocked connections that reference your policy.
- You can also check the boot log on the device:

  ```bash
  tail /var/log/crowdsec-lists-boot.log
  ```

---

## Optional: Make it survive firmware updates

The files under `/data` stay after a firmware update.  
For the automatic startup to keep working after an update you also need an on-boot runner (such as the community `unifi-utilities` / `unifi-common` project). Once that is installed, the script we placed in `/data/on_boot.d/` will run after every boot and every firmware update.

---

## Troubleshooting

| Problem | What to check |
|---------|----------------|
| No list files created | Run `/data/on_boot.d/99-crowdsec-lists.sh` and look at `/var/log/crowdsec-lists-boot.log`. Make sure the API key file exists and CrowdSec is reachable. |
| Web server not responding | Check that port 8081 is not blocked. Run `curl http://127.0.0.1:8081/crowdsec-v4-1.txt` on the device itself. |
| UniFi list stays empty or shows an error | Confirm the URL is reachable from the Cloud Key / gateway. Try the `curl` command above. Check for typos in the URL. |
| Lists disappear after reboot | Confirm `/data/on_boot.d/99-crowdsec-lists.sh` exists and is executable. Check the boot log. |
| “jq not found” or similar | The on-boot script tries to install missing tools. If it fails, install `jq` manually and run the script again. |

If you get stuck, look at the log files mentioned above and note the exact error message. That usually points to the next step.
