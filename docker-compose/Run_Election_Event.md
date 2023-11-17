# Run an Election Event in a local Docker Development Environment

**The Secure Data Manager must be installed on a Windows machine. An installation on Linux or macOS is currently not supported.**\
**In order to facilitate the testing in a local development environment this guide simplifies certain configurations.**\
**All keys, certificates and passwords provided are pregenerated for the purpose of these tests only.**\
**Make sure the system is ready using the ```docker ps``` command to check that all docker containers are healthy.**

**Placeholders:**

- INSTANCE: SetupSDM | OnlineSDM | TallySDM
- N: Number 1..2

## Instances of the SDM

Running an Election Event requires three separate instances of the Secure Data Manager (SDM), normally deployed on different machines.\
To facilitate testing, this guide describes how to run a test when all three instances of the SDM are deployed on a single machine:

- ```C:/tmp/secure-data-manager-<version>/SetupSDM/SecureDataManager.exe```
- ```C:/tmp/secure-data-manager-<version>/OnlineSDM/SecureDataManager.exe```
- ```C:/tmp/secure-data-manager-<version>/TallySDM/SecureDataManager.exe```

### One instance of the SDM is deployed on a machine connected to the internet:

- Online SDM: Instance of the SDM which connects to the voter-portal.

![Online SDM](../.gitlab/media/online-sdm.png)

### Two instances of the SDM are deployed on airgapped machines:

- **Setup SDM**: Instance of the SDM which generates the Election Event configuration.

![Setup SDM](../.gitlab/media/setup-sdm.png)

- **Tally SDM**: Instance of the SDM which performs the offline mixing and decryption after an Election Event.

![Tally SDM](../.gitlab/media/tally-sdm.png)

---

## Day 1 - Setting up the election event

### Setup SDM - Preconfiguration:

![Setup SDM](../.gitlab/media/setup-sdm.png)

**Workflow**

1. Launch the Setup SDM in ```C:/tmp/secure-data-manager-<version>/SetupSDM/SecureDataManager.exe```.
2. Click **PRECONFIGURE**. The preconfiguration process will start, utilizing the files found in the
   directory ```C:/tmp/secure-data-manager-<version>/SetupSDM/sdm/input```. A new entry will be added to the **Election Events**.
3. Select the newly created **Urnengang Template** election event using the checkbox.
4. Click **EXPORT**.
5. Select an arbitrary location for the export, e.g. ```C:/tmp/1-export-Post_E2E_DEV.sdm```.
6. Close the Setup SDM.

### Online SDM - Import preconfiguration:

In real Election Events the export and transfer between the air-gapped machines are performed with USB Sticks.

![Online SDM](../.gitlab/media/online-sdm.png)

**Workflow:**

1. Launch the Online SDM in ```C:/tmp/secure-data-manager-<version>/OnlineSDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the previously exported content to ```C:/tmp/1-export-Post_E2E_DEV.sdm```.
4. Click **Open**.

---

### Online SDM - Request and import the CC-Keys

This function provides the public keys of the control components.
These keys are crucial for verifiability and privacy protection in the cryptographic protocol.

**Workflow:**

1. Select **Urnengang Template** in the **Election Events** using the checkbox.
2. Click on **REQUEST CC KEYS** to start the request/import.
3. Wait for successful confirmation by the SDM.

---

### Online SDM - Export Election Event

**Workflow:**

1. Click **Election Events**.
2. Select **Urnengang Template** in the **Election Events** using the checkbox.
3. Click **EXPORT**.
4. Select an arbitrary location for the export, e.g. ```C:/tmp/2-export-Post_E2E_DEV.sdm```.
5. Close the Online SDM.

---

### Setup SDM - Import Election Event

![Setup SDM](../.gitlab/media/setup-sdm.png)

**Workflow:**

1. Launch the Setup SDM in ```C:/tmp/secure-data-manager-<version>/SetupSDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the Election Event previously exported to ```C:/tmp/2-export-Post_E2E_DEV.sdm```.
4. Click **Open**.

---

### Setup SDM - Constitute the Admin Board

**Workflow:**

1. Click **Administration Boards**.
2. Select **Post_E2E_DEV** in the **Administration Boards** using the checkbox.
3. Click **CONSTITUTE**.
4. For each member of the Administration Board:
    + Insert and confirm the member password. It must respect the policy shown below.
    + We suggest the first password to be ```Password_AB1_Password_AB1``` and the second to be ```Password_AB2_Password_AB2```.
5. Once the two members passwords have been successfully entered. Click on **CONSTITUTE**.
6. Wait for the confirmation message of successful constitution.

---

### Setup SDM - Secure the Election Event

**Workflow:**

1. Click **Election Events**.
2. Select **Urnengang Template** in the **Election Events** using the checkbox.
3. Click **SECURE**.
4. The status of the Election Event will change to **Ready** once the secure process is finished.

---

### Setup SDM - Activate the Administration Board

**Workflow:**

1. Click on ```Urnengang Template``` link to enter into the election event itself.
2. Click **ACTIVATE ADMINISTRATION BOARD**.
3. Since the configuration specifies a threshold to 1 member, you are required only to enter one of the two members password.
    + The suggested password were ```Password_AB1_Password_AB1``` and ```Password_AB2_Password_AB2```.
4. Once you entered successfully at least one of the two passwords, click **ACTIVATE**.
5. Wait for the successful confirmation message.

---

### Setup SDM - Update Ballot and Precompute Voting Card Sets

**Workflow:**

1. Click **Ballots**.
2. Click **UPDATE**.
3. Click **Voting Card Sets**.
4. Select **LOCKED** tab.
5. Click **PRECOMPUTE** (*This process can take some time*) and wait for all entries to be switched to the **PRE-COMPUTED** tab.

---

### Setup SDM - Export Election Event

**Workflow:**

1. Click **Election Events**.
2. Select **Urnengang Template** in the **Election Events** using the checkbox.
3. Click **EXPORT**.
4. Select an arbitrary location for the Election Event, e.g. ```C:/tmp/3-export-Post_E2E_DEV.sdm```.
5. Close the Setup SDM.

---

### Online SDM - Import Election Event

![Online SDM](../.gitlab/media/online-sdm.png)

**Workflow:**

1. Launch the Online SDM in ```C:/tmp/secure-data-manager-<version>/OnlineSDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the Election Event previously exported to ```C:/tmp/3-export-Post_E2E_DEV.sdm```.
4. Click **Open**.

---

### Online SDM - Compute and Download Voting Card Sets

**Workflow:**

1. Click **Election Events**.
2. Click on ```Urnengang Template``` link to enter into the election event itself.
3. Click **Voting Card Sets**.
4. Select **PRE-COMPUTED** tab.
5. Click **COMPUTE** (*The entries switch to the **COMPUTING** tab - This process can take some time*).
6. Click **UPDATE COMPUTING STATUS** repeatedly until all Voting Card Sets appear under **COMPUTED**.
7. Select **COMPUTED** tab.
8. Click **DOWNLOAD ALL VOTING CARD SETS** and wait until all Voting Card Sets have been moved to the **DOWNLOADED** tab.

---

### Online SDM - Export Election Event

**Workflow:**

1. Click **Election Events**.
2. Select **Urnengang Template** in the **Election Events** using the checkbox.
3. Click **EXPORT**.
4. Select an arbitrary location for the Election Event, e.g. ```C:/tmp/4-export-Post_E2E_DEV.sdm```.
5. Close the Online SDM.

---

### Setup SDM - Import Election Event

![Setup SDM](../.gitlab/media/setup-sdm.png)

**Workflow:**

1. Launch the Setup SDM in ```C:/tmp/secure-data-manager-<version>/SetupSDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the Election Event previously exported to ```C:/tmp/4-export-Post_E2E_DEV.sdm```.
4. Click **Open**.

---

### Setup SDM - Generate Voting Card Sets

**Workflow:**

1. Click **Election Events**.
2. Click on ```Urnengang Template``` link to enter into the election event itself.
3. Click **Voting Card Sets**.
4. Select **DOWNLOADED** tab.
5. Click **GENERATE** (*The entries switch to the **GENERATING** tab - This process can take some time*).
6. Click **UPDATE GENERATING STATUS** repeatedly until all Voting Card Sets appear under **GENERATED**.

---

### Setup SDM - Sign Voting Card Sets

**Workflow:**

1. Select **GENERATED** tab.
2. Click **ACTIVATE ADMINISTRATION BOARD**.
3. Since the configuration specifies a threshold to 1 member, you are required only to enter one of the two members password.
    + The suggested password were ```Password_AB1_Password_AB1``` and ```Password_AB2_Password_AB2```.
4. Once you entered successfully at least one of the two passwords, click **ACTIVATE**.
5. Wait for the successful confirmation message.
6. Click **SIGN**.
7. All Voting Card Sets are now under **SIGNED** tab.

---

### Setup SDM - Generate print file

**Workflow:**

1. Select **SIGNED** tab.
2. Click **GENERATE PRINT FILE** and wait for successful confirmation message.

---

### Setup SDM - Export Election Event

**Workflow:**

1. Click **Election Events**.
2. Select **Urnengang Template** in the **Election Events** using the checkbox.
3. Click **EXPORT**.
4. Select an arbitrary location for the Election Event, e.g. ```C:/tmp/5-export-Post_E2E_DEV.sdm```.
5. Close the Setup SDM.

---

### Online SDM - Import Election Event and upload data

![Online SDM](../.gitlab/media/online-sdm.png)

1. Launch the Online SDM in ```C:/tmp/secure-data-manager-<version>/OnlineSDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the Election Event previously exported to ```C:/tmp/5-export-Post_E2E_DEV.sdm```.
4. Click **Open**.
5. Click on ```Urnengang Template``` link to enter into the election event itself.
6. Click **Voting Card Sets**.
7. Select **SIGNED** tab.
8. Click **UPLOAD** and wait for successful confirmation message.

---

### Online SDM - Export Election Event

**Workflow:**

1. Click **Election Events**.
2. Select **Urnengang Template** in the **Election Events** using the checkbox.
3. Click **EXPORT**.
4. Select an arbitrary location for the Election Event, e.g. ```C:/tmp/6-export-Post_E2E_DEV.sdm```.
5. Close the Online SDM.

---

## Day 2 - Release of the election event

### Setup SDM - Import Election Event

![Setup SDM](../.gitlab/media/setup-sdm.png)

**Workflow:**

1. Launch the Setup SDM in ```C:/tmp/secure-data-manager-<version>/SetupSDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the Election Event previously exported to ```C:/tmp/6-export-Post_E2E_DEV.sdm```.
4. Click **Open**.

---

### Setup SDM - Constitute Electoral Board

**Workflow:**
1. Click **Election Events**.
2. Click on ```Urnengang Template``` link to enter into the election event itself.
3. Click **Electoral Board**.
4. Click **CONSTITUTE**.
5. Enter two times the EB1 password (*e.g. ```Password_EB1_Password_EB1```*).
6. Click **OK**.
7. Enter two times the EB2 password (*e.g. ```Password_EB2_Password_EB2```*).
8. Click **OK**.
9. Click **CONSTITUTE** in the constitution popup window.
10. Wait for successful confirmation by the SDM. The status of the electoral board will change to **Ready**.

---

### Setup SDM - Sign Electoral Board

**Workflow:**

1. Click **Electoral Board**.
2. Click **ACTIVATE ADMINISTRATION BOARD**.
3. Since the configuration specifies a threshold to 1 member, you are required only to enter one of the two members password.
   + The suggested password were ```Password_AB1_Password_AB1``` and ```Password_AB2_Password_AB2```.
4. Once you entered successfully at least one of the two passwords, click **ACTIVATE**.
5. Wait for the successful confirmation message.
6. Click **SIGN**. 
7. Wait for successful confirmation by the SDM. The status of the electoral board will change to **Signed**.

---

### Setup SDM - Sign Test Ballot Boxes

**Workflow:**

1. Click **Ballot Boxes**.
2. Select **READY** tab.
3. Select **TEST** sub-tab.
4. Click **SIGN**.
5. All Ballot Boxes are now under **SIGNED**.

---

### Setup SDM - Export Election Event and Transfer to the Online SDM

**Workflow:**

1. Click **Election Events**.
2. Select **Urnengang Template** in the **Election Events** using the checkbox.
3. Click **EXPORT**.
4. Select an arbitrary location for the Election Event, e.g. ```C:/tmp/7-export-Post_E2E_DEV.sdm```.
5. Wait until all data has successfully been exported.
6. Close the Setup SDM.

---

### Online SDM - Import Election Event in the Online SDM

![Online SDM](../.gitlab/media/online-sdm.png)

**Workflow:**

1. Launch the Online SDM in ```C:/tmp/secure-data-manager-<version>/OnlineSDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the Election Event previously exported to ```C:/tmp/7-export-Post_E2E_DEV.sdm```.
4. Click **OK**.

---

### Online SDM - Upload Election Event

**Workflow:**

1. Click **Election Events**.
2. Click on ```Urnengang Template``` link to enter into the election event itself.
3. Click **Ballot Boxes**.
4. Select **TEST** sub-tab.
5. Select **SIGNED** tab.
6. Click **UPLOAD**.
7. Verify that all elements were successfully signed and uploaded:
    + Ballots
    + Voting Card Sets
    + Electoral Board
    + Ballot Boxes
8. Close the Online SDM.

## Voter-portal

Voting is done from a WEB browser.

### Voter-portal - Submit Votes from the browser

**Workflow:**

The Election Event ID &lt;EEID&gt; is a hex number, e.g. ```89366520BD5AE183DD6B28AA81D25448```.
The current &lt;EEID&gt; corresponds to the folder name in ```C:/tmp/secure-data-manager-<version>/SetupSDM/sdm/config```.

1. Open the following URL in your browser: http://localhost:7000/vote/#/legal-terms/<EEID>.
2. Acknowledge the **Legal Terms**.
3. In order to authenticate yourself as a voter, enter:
    + the **{Start Voting Key}**
    + the **Date of birth** ```01.06.1944``` (for all voters as a test value).
    + then click **Start**
4. Make your selection and click **Next**.
5. Review your choice and click **Seal ballot**.
6. Confirm your choice with your **{Ballot Casting Key}**
7. Verify the displayed **{Vote Cast Return Code}**.
8. Click **Quit**

The information in points 1 to 8 in ```{}``` are described below:

+ Start Voting Key: Initializing (e.g. fxyugfs7x3gvnyg36poevv4e)
+ Ballot Casting Key: Confirmation (e.g. 558570817)
+ Vote Cast Return Code: Finalization (e.g. 50383416)

For each voting card, the first 3 values can be found
in ```C:/tmp/secure-data-manager-<version>/SetupSDM/sdm/config/<EEID>/ONLINE/printing/evoting-print_Post_E2E_DEV.xml``` right below each ```<votingCard>``` tag: \
\
![img.png](../.gitlab/media/evoting-print_Post_E2E_DEV.png)

---

## Day 3 - Closing of the election event

![Online SDM](../.gitlab/media/online-sdm.png)

### Online SDM - Mixing the Ballot Boxes

**Workflow:**

1. Launch the Online SDM in ```C:/tmp/secure-data-manager-<version>/OnlineSDM/SecureDataManager.exe```.
1. Click **Election Events**.
2. Click on ```Urnengang Template``` link to enter into the election event itself.
3. Click **Ballot Boxes**.
4. Select **SIGNED** tab.
5. Select **TEST** sub-tab.
6. Select all Ballot Boxes using the checkboxes.
7. Click **MIX**.
8. Enter the shown Confirmation Code, then click **CONFIRM**.
9. Select **MIXING** tab.
10. Click **UPDATE MIXING STATUS** repeatedly until all Ballot Boxes appear under **MIXED** (*This process can take
    some time*).
11. Select **MIXED** tab.

---

### Online SDM - Download the Ballot Boxes

**Workflow:**

1. Select **MIXED** tab.
2. Select **TEST** sub-tab.
3. Select all Ballot Boxes using the checkboxes.
5. Click **DOWNLOAD**.
4. Wait until all Ballot Boxes appear under **DOWNLOADED**.

---

### Online SDM - Export Election Event

**Workflow:**

1. Click **Election Events**.
2. Select ```Urnengang Template```.
3. Click **EXPORT**.
4. Select an arbitrary location for the Election Event, e.g. ```C:/tmp/8-export-Post_E2E_DEV.sdm```.
5. Wait until all data has successfully been exported.
6. Close the Online SDM.
---

### Tally SDM - Import Election Event

![Tally SDM](../.gitlab/media/tally-sdm.png)

**Workflow:**

1. Launch the Tally SDM in ```C:/tmp/secure-data-manager-<version>/TallySDM/SecureDataManager.exe```.
2. Click **IMPORT**.
3. Select the Election Event previously exported to ```C:/tmp/8-export-Post_E2E_DEV.SDM```.
4. Click **OK**.

---

### Tally SDM - Activate the Administration Board

**Workflow:**

1. Click **Election Events**.
2. Click on ```Urnengang Template``` link to enter into the election event itself.
3. Click **ACTIVATE ADMINISTRATION BOARD**.
4. Since the configuration specifies a threshold to 1 member, you are required only to enter one of the two members password.
   + The suggested password were ```Password_AB1_Password_AB1``` and ```Password_AB2_Password_AB2```.
5. Once you entered successfully at least one of the two passwords, click **ACTIVATE**.
6. Wait for the successful confirmation message.

---

### Tally SDM - Decryption and Election Results

**Workflow:**

1. Click **Ballot Boxes**.
2. Select **DOWNLOADED** tab.
3. Select **TEST** sub-tab.
4. Select all Ballot Boxes using the checkboxes.
5. Click **DECRYPT**.
6. Enter the EB1 password (*e.g. ```Password_EB1_Password_EB1```*) then click **OK**.
7. Enter the EB2 password (*e.g. ```Password_EB2_Password_EB2```*) then click **OK**.
8. Click **ACTIVATE**.
9. Wait until all data has successfully been decrypted.
10. Select **DECRYPTED** tab.
11. Select **TEST** sub-tab.
12. Verify that all Ballot Boxes appear.


The list of prime numbers corresponding to the chosen voting options can be found in the file tallyComponentVotesPayload.json under
    ```C:/tmp/secure-data-manager-<version>/TallySDM/sdm/config/<EEID>/ONLINE/electionInformation/ballots/<ballotID>/ballotBoxes/<ballotBoxID>```

---

### Tally SDM - Generate tally files

**Workflow:**

1. Click **Ballot Boxes**.
2. Select **DECRYPTED** tab.
3. Select **TEST** sub-tab.
1. Click **GENERATE TALLY FILES** and wait for successful generation message.
2. The results of the Election Event can be found under ```C:/tmp/secure-data-manager-<version>/TallySDM/sdm/config/<EEID>/CUSTOMER/output``` as XML
   files.

---

## Day 4 - Data deletion

### Cleanup

In order to re-run the Election Event a cleanup of the previous Election Event is needed.

**Workflow:**
For each SDM instance <INSTANCE> (SetupSDM, OnlineSDM, TallySDM) delete following files and directories:

- ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/config/*.*```
- ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/logs```
- ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/sdmConfig/elections_config.json```
- ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/sdmDB```