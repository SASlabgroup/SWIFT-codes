L0: raw data (usually 1-4 Hz) stored locally on SD card

L1: ensemble results (usually 12 minutes) determined via onboard processing.  These are sent via telemetry, but also stored on the SD card.  Calling the L1 function simply pulls these L1 results from the SD card direction… the ensemble results are not re-made from the raw at this level.  

L2: simple QC applied to the L1 ensembles… still fundamentally relies on the onboard processing to produce the ensembles, and QC is based solely on the ensemble values (not raw data). 

L3: post-processing of raw (L0) data using more nuanced / sophisticated QC of individual points and memory intensive processing algorithms.   Only at this point do we bypass the on-board processing and go back to the raw data.   Which records to process (and which to skip) are informed by the L2 products, but that can be bypassed… or can be merged if flagging to only reprocessing certain sensor payload.