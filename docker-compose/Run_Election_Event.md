# Run an Election Event in a local Docker Development Environment

**The Secure Data Manager must be installed on a Windows machine. An installation on Linux or macOS is currently not supported.**\
**In order to facilitate the testing in a local development environment this guide simplifies certain configurations.**\
**All keys, certificates and passwords provided are pre-generated for the purpose of these tests only.**\
**Make sure the system is ready using the ```docker ps``` command to check that all docker containers are healthy.**

**Placeholders:**

- INSTANCE: SetupSDM | OnlineSDM | TallySDM
- N: Number 1..2

## Instances of the SDM

Running an Election Event requires three separate instances of the Secure Data Manager (SDM), normally deployed on different machines.\
To facilitate testing, this guide describes how to run a test when all three instances of the SDM are deployed on a single machine:

- ```C:/tmp/secure-data-manager-<version>/SetupSDM```
- ```C:/tmp/secure-data-manager-<version>/OnlineSDM```
- ```C:/tmp/secure-data-manager-<version>/TallySDM```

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

### Setup SDM - Upload Preconfiguration File

![Setup SDM](../.gitlab/media/setup-sdm.png)

**Workflow**

1. Launch the Setup SDM by running the file `start-sdm-setup.bat` located at: `C:/tmp/secure-data-manager-<version>/SetupSDM/`, and then navigating to the following URL in a browser: `http://localhost:4200/` .
2. Check the SDM is in the step **Upload**.
3. Find the file `configuration-anonymized.xml` in the directory `C:/tmp/secure-data-manager-<version>/SetupSDM/sdm/input`.
4. Drag the file to the box **Click or drag file to this area to import**. Or click on the box and select the file `configuration-anonymized.xml`.
5. Verify the correct file has been imported by reading the preview.
6. Click **Upload** to upload the preconfiguration file.
7. Wait for the process to finish successfully.
8. Click **Next**.

---

### Setup SDM - Preconfiguration of Election Event

**Workflow**

1. Check the SDM is in the step **Preconfigure**.
2. Insert a value for the encryption parameter seed:
   + The seed must respect the policy shown below the box.
   + We suggest the seed value `NE_20231124_TT04`.
3. Verify the expected event is being preconfigured by reading the event summary.
4. Click **Preconfigure** to preconfigure the event.
5. Wait for process to finish successfully.
6. Click **Next**.

---

### Setup SDM - Precomputation of Voting Cards

**Workflow**

1. Check the SDM is in the step **Precompute**.
2. Click **Precompute** to precompute the voting cards.
3. Wait for process to finish successfully.
4. Click **Next**.

---

### Setup SDM - Export Election Event [1]

**Workflow**

1. Check the SDM is in the step **Export [1]**.
2. Verify the export info:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the export filename, e.g. `export-[1]-Post_E2E_DEV-<yyyyMMdd_HHmm>.sdm`
3. Click **Export** to export the election event.
4. Wait for process to finish successfully.
5. Click **Next**.
6. Close the Setup SDM backend window.

---

### Online SDM - Import Election Event [1]

In real Election Events the export and transfer between the air-gapped machines are performed with USB Sticks.

![Online SDM](../.gitlab/media/online-sdm.png)

**Workflow:**

1. Launch the Online SDM by running the file `start-sdm-online.bat` located at: `C:/tmp/secure-data-manager-<version>/OnlineSDM/`, and then navigating to the following URL in a browser: `http://localhost:4202/` .
2. Check the SDM is in the step **Import [1]**.
3. Find the previously exported file (e.g. `C:/tmp/export-[1]-Post_E2E_DEV-20240220_1605.sdm`).
4. Drag the file to the box **Click or drag file to this area to import**. Or click on the box and select the previously exported file.
5. Click **Import** to import the election event.
6. Wait for process to finish successfully.
7. Click **Next**.

---

### Online SDM - Request Encryption Keys of the Control Components

This function provides the public keys of the control components.
These keys are crucial for verifiability and privacy protection in the cryptographic protocol.

**Workflow:**

1. Check the SDM is in the step **Request CC keys**.
2. Click **Request** to request the encryption keys of the Control Components.
3. Wait for process to finish successfully.
4. Click **Next**.

---

### Online SDM - Computation Voting Cards

**Workflow:**

1. Check the SDM is in the step **Compute**.
2. Click **Compute** to compute the voting cards.
3. Wait for process to finish successfully. This step takes time.
4. Click **Next**.

---

### Online SDM - Download Voting Cards

**Workflow:**

1. Check the SDM is in the step **Download**.
2. Click **Download** to download the voting cards.
3. Wait for process to finish successfully.
4. Click **Next**.

---

### Online SDM - Export Election Event [2]

**Workflow:**

1. Check the SDM is in the step **Export [2]**.
2. Verify the export info:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the export filename, e.g. `export-[2]-Post_E2E_DEV-<yyyyMMdd_HHmm>.sdm`
3. Click **Export** to export the election event.
4. Wait for process to finish successfully.
5. Click **Next**.
6. Close the Online SDM backend window.

---

### Setup SDM - Import Election Event [2]

![Setup SDM](../.gitlab/media/setup-sdm.png)

**Workflow:**

1. Launch the Setup SDM by running the file `start-sdm-setup.bat` located at: `C:/tmp/secure-data-manager-<version>/SetupSDM/`, and then navigating to the following URL in a browser: `http://localhost:4200/` .
2. Check the SDM is in the step **Import [2]**.
3. Find the previously exported file (e.g. `C:/tmp/export-[2]-Post_E2E_DEV-20240220_1630.sdm`).
4. Drag the file to the box **Click or drag file to this area to import**. Or click on the box and select the previously exported file.
5. Click **Import** to import the election event.
6. Wait for process to finish successfully.
7. Click **Next**.

---

### Setup SDM - Generation of Voting Cards

**Workflow:**

1. Check the SDM is in the step **Generate**.
2. Click **Generate** to generate the voting cards.
3. Wait for process to finish successfully.
4. Click **Next**.

---

### Setup SDM - Generation of the Print File

**Workflow:**

1. Check the SDM is in the step **Print File**.
2. Click **Generate** to generate the print file.
3. Wait for process to finish successfully.
4. Verify the print file is present:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the filename, e.g. `evoting-print_Post_E2E_DEV.xml`
5. Click **Next**.

---

### Setup SDM - Export Election Event [3]

**Workflow:**

1. Check the SDM is in the step **Export [3]**.
2. Verify the export info:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the export filename, e.g. `export-[3]-Post_E2E_DEV-<yyyyMMdd_HHmm>.sdm`
3. Click **Export** to export the election event.
4. Wait for process to finish successfully.
5. Click **Next**.
6. Close the Setup SDM backend window.

---

### Online SDM - Import Election Event [3]

![Online SDM](../.gitlab/media/online-sdm.png)

1. Launch the Online SDM by running the file `start-sdm-online.bat` located at: `C:/tmp/secure-data-manager-<version>/OnlineSDM/`, and then navigating to the following URL in a browser: `http://localhost:4202/` .
2. Check the SDM is in the step **Import [3]**.
3. Find the previously exported file (e.g. `C:/tmp/export-[3]-Post_E2E_DEV-20240220_1638.sdm`).
4. Drag the file to the box **Click or drag file to this area to import**. Or click on the box and select the previously exported file.
5. Click **Import** to import the election event.
6. Wait for process to finish successfully.
7. Click **Next**.

---

### Online SDM - Upload Configuration 1

**Workflow:**

1. Check the SDM is in the step **Upload Configuration 1**.
2. Click **Upload** to upload the Day 1 configuration.
3. Wait for process to finish successfully.
4. Click **Next**.
5. Close the Online SDM backend window.

---

## Day 2 - Release of the election event

### Setup SDM - Constitution of the Electoral Board

**Workflow:**

1. Check the SDM is in the step **Electoral Board**.
2. Choose a password for the Electoral Board member 1:
   + The Electoral Board passwords must respect the policy shown below the boxes.
   + We suggest the password `Password_EB1_Password_EB1`.
3. Enter the chosen password in the **Choose password** and **Confirm password** boxes.
4. Click **Set password**.
5. Repeat the same steps 2, 3 and 4 for the Electoral Board member 2. We suggest the password `Password_EB2_Password_EB2`.
6. Verify all passwords are set.
7. Click **Constitute** to constitute the Electoral Board.
8. Wait for process to finish successfully.
9. Click **Next**.

---

### Setup SDM - Collecting Setup Data for the Verifier

**Workflow:**

1. Check the SDM is in the step **Verifier (Setup)**.
2. Verify the dataset info:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the filenames, e.g. `dataset-CONTEXT-<EEID>.zip` and `dataset-SETUP-<EEID>.zip`
3. Click **Collect** to collect the context and setup data for the Verifier.
4. Wait for process to finish successfully.
5. Click **Next**.

---

### Setup SDM - Export Election Event [4]

**Workflow:**

1. Check the SDM is in the step **Export [4]**.
2. Verify the export info:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the export filename, e.g. `export-[4]-Post_E2E_DEV-<yyyyMMdd_HHmm>.sdm`
3. Click **Export** to export the election event.
4. Wait for process to finish successfully.
5. Close the Setup SDM backend window.

---

### Online SDM - Import Election Event [4]

![Online SDM](../.gitlab/media/online-sdm.png)

**Workflow:**

1. Launch the Online SDM by running the file `start-sdm-online.bat` located at: `C:/tmp/secure-data-manager-<version>/OnlineSDM/`, and then navigating to the following URL in a browser: `http://localhost:4202/` .
2. Check the SDM is in the step **Import [4]**.
3. Find the previously exported file (e.g. `C:/tmp/export-[4]-Post_E2E_DEV-20240220_1707.sdm`).
4. Drag the file to the box **Click or drag file to this area to import**. Or click on the box and select the previously exported file.
5. Click **Import** to import the election event.
6. Wait for process to finish successfully.
7. Click **Next**.

---

### Online SDM - Upload Configuration 2

**Workflow:**

1. Check the SDM is in the step **Upload Configuration 2**.
2. Click **Upload** to upload the Day 2 configuration.
3. Wait for process to finish successfully.
4. Click **Next**.
5. Close the Online SDM backend window.

---

## Voter-portal

Voting is done from a WEB browser.

### Voter-portal - Submit Votes from the browser

**Workflow:**

The Election Event ID `<EEID>` is a hex number, e.g. ```89366520BD5AE183DD6B28AA81D25448```.
The current `<EEID>` corresponds to the folder name in ```C:/tmp/secure-data-manager-<version>/SetupSDM/sdm/config```.

1. Open the following URL in your browser: `http://localhost:7000/vote/#/legal-terms/<EEID>`.
2. Acknowledge the **Legal Terms** and click **Next**.
3. In order to authenticate yourself as a voter, enter:
    + the `{Start Voting Key}`.
    + the **Date of birth** ```01.06.1944``` (for all voters as a test value).
    + then click **Start**.
4. Make your selection and click **Next**.
5. Review your choice and click **Seal ballot**.
6. Confirm your choice with your `{Ballot Casting Key}`
7. Verify the displayed `{Vote Cast Return Code}`.
8. Click **Quit**.

The information in points 1 to 8 in ```{}``` are described below:

+ Start Voting Key: Initializing (e.g. fxyugfs7x3gvnyg36poevv4e)
+ Ballot Casting Key: Confirmation (e.g. 558570817)
+ Vote Cast Return Code: Finalization (e.g. 50383416)

For each voting card, the first 3 values can be found in the output folder ```C:/tmp/evoting-print_Post_E2E_DEV.xml``` 
right below each ```<votingCard>``` tag: \
\
![img.png](../.gitlab/media/evoting-print_Post_E2E_DEV.png)

---

## Day 3 - Closing of the election event

![Online SDM](../.gitlab/media/online-sdm.png)

### Online SDM - Mixing and Downloading Ballot Box(es)

**Workflow:**

1. Launch the Online SDM by running the file `start-sdm-online.bat` located at: `C:/tmp/secure-data-manager-<version>/OnlineSDM/`, and then navigating to the following URL in a browser: `http://localhost:4202/` .
2. Check the SDM is in the step **Mix & Download**.
3. Select all the ballot boxes using the checkbox.
4. Click **Mix and Download Ballot Boxes** to mix and download the ballot boxes.
5. Click **Confirm** to start the mixing and downloading process.
6. Wait for process to finish successfully.
7. Click **Export** to export the election event.
8. Verify the export file is present:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the export filename, e.g. `export-[5]-Post_E2E_DEV-<yyyyMMdd_HHmm>.sdm`
9. Close the Online SDM backend window.

---

### Tally SDM - Import Election Event [5]

![Tally SDM](../.gitlab/media/tally-sdm.png)

**Workflow:**

1. Launch the Tally SDM by running the file `start-sdm-tally.bat` located at: `C:/tmp/secure-data-manager-<version>/TallySDM/`, and then navigating to the following URL in a browser: `http://localhost:4201/` .
2. Check the SDM is in the step **Import [5]**.
3. Find the previously exported file (e.g. `C:/tmp/export-[5]-Post_E2E_DEV-20240220_1807.sdm`).
4. Drag the file to the box **Click or drag file to this area to import**. Or click on the box and select the previously exported file.
5. Click **Import** to import the election event.
6. Wait for process to finish successfully.
7. Click **Next**.

---

### Tally SDM - Decryption Ballot Boxes

**Workflow:**

1. Check the SDM is in the step **Decrypt**.
2. Select all the ballot boxes using the checkbox.
3. Click **Decrypt Ballot Boxes** to decrypt the ballot boxes.
4. Click **Confirm** to start the decrypting process.
5. Enter the password for the Electoral Board member 1 and click **Validate**.
   + The suggested password was `Password_EB1_Password_EB1`.
6. Enter the password for the Electoral Board member 2 and click **Validate**.
   + The suggested password was `Password_EB2_Password_EB2`.
7. Click **Next**.
8. Wait for process to finish successfully. This process takes time.
9. Click **Tally** to collect the tally files.
10. Verify the tally files are present:
    + the target folder, e.g. `C:/tmp/sdm-output`
    + the filenames, e.g. `eCH-0110_Post_E2E_DEV.xml`, `eCH-0222_Post_E2E_DEV.xml` and `evoting-decrypt_Post_E2E_DEV.xml`
11. Click **Next**.

The results of the Election Event can be found in the tally files. The list of prime numbers corresponding to the chosen voting options can be found in the file `tallyComponentVotesPayload.json` under
```C:/tmp/secure-data-manager-<version>/TallySDM/sdm/config/<EEID>/ONLINE/electionInformation/ballots/<ballotID>/ballotBoxes/<ballotBoxID>```


---

### Tally SDM - Collecting Tally Data for the Verifier

**Workflow:**

1. Check the SDM is in the step **Verifier (Tally)**.
2. Verify the dataset info:
   + the target folder, e.g. `C:/tmp/sdm-output`
   + the filenames, e.g. `dataset-TALLY-<EEID>.zip`
3. Click **Collect** to collect the context and setup data for the Verifier.
4. Wait for process to finish successfully.
5. Close the Tally SDM backend window.

---

## Day 4 - Data deletion

### Cleanup

In order to re-run the Election Event a cleanup of the previous Election Event is needed.

**Workflow:**

1. For each SDM instance `<INSTANCE>` (SetupSDM, OnlineSDM, TallySDM) delete following files and directories:
   + ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/config/*.*```
   + ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/logs```
   + ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/sdmConfig/elections_config.json```
   + ```C:/tmp/secure-data-manager-<version>/<INSTANCE>/sdm/sdmDB```
2. For the SetupSDM rename the following file to `configuration-anonymized.xml`:
   + ```C:/tmp/secure-data-manager-<version>/SetupSDM/sdm/input/<EEID>-configuration-anonymized.xml```
