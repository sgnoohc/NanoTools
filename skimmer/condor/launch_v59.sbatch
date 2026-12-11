#!/bin/bash
#SBATCH --job-name=v59_launch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=96:00:00
#SBATCH --output=logs_v59/submit_v59.log
#SBATCH --error=logs_v59/submit_v59.log

# v59: re-skim of every official-NanoAODv12 dataset of the ZZZ request with the jet-ID fix (binary 488b6172):
# v57's 2022/2023 part (run3_data_2223_v12 = 47 data, run3_bkg_2223_v12 = 160 MC) + v58's 9 ext1. Official v12 has no
# Jet_{ch,ne}Multiplicity, so v57/v58 carried only the stored ID (Jet_jetId_v12); the new binary also writes Jet_jetId =
# that ID with JME's v12 correction (ObjectSelection_Jets.h correctedV12JetId), the same float 0/2/6 convention as every
# other campaign. Other formats are bit-identical to bc0fbfe8. 4LepExtra. Replaces v57/v58's v12 links in v54.
# Runs on a compute node, never a login node.

cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
export X509_USER_PROXY=$HOME/private/x509_proxy
export X509_CERT_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/certificates
export X509_VOMS_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/vomsdir

SAMPLES="run3_data_2223_v12,run3_bkg_2223_v12,run3_bkg_2223_v12_ext1"
CH=4LepExtra

echo "host=$(hostname)  start=$(date)"
echo "=== GATE: dry run ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v59 \
    --pack-size 6 --dry-run > logs_v59/dryrun_gate_v59.log 2>&1
rc=$?
echo "dry-run rc=${rc}"
grep -E "^=== Group" logs_v59/dryrun_gate_v59.log
echo "  datasets: $(grep -c '^  --- /' logs_v59/dryrun_gate_v59.log)"
if [ "$rc" -ne 0 ]; then
    echo "DRY RUN FAILED -- refusing to submit"
    grep -A6 Traceback logs_v59/dryrun_gate_v59.log | head -12
    exit 1
fi

echo "=== REAL SUBMISSION ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v59 \
    --pack-size 6 --cpus-per-subjob 1
echo "V59_RC=$?  end=$(date)"
