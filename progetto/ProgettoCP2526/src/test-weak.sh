#!/bin/bash

## Uso:
##   ./test-weak.sh <omp|mpi> <num_workers> --shifts <max_shifts> [--nodes <num_nodes>]
## Esempi:
##   ./test-weak.sh omp 4 --shifts 8192
##   ./test-weak.sh mpi 8 --shifts 16384 --nodes 2

if [ -z "$1" ] || [ -z "$2" ]; then
    echo "Usage: $0 <omp|mpi> <num_workers> --shifts <max_shifts> [--nodes <num_nodes>]"
    exit 1
fi

IMPL="$1"
PROCS="$2"
shift 2

NODES=""
MAX_SHIFTS=2048

while [ $# -gt 0 ]; do
    case "$1" in
        --nodes|-n)
            if [ -z "$2" ]; then
                echo "Error: --nodes requires a number of nodes."
                exit 1
            fi
            NODES="$2"
            shift 2
            ;;
        --shifts|-m)
            if [ -z "$2" ]; then
                echo "Error: --shifts requires a value."
                exit 1
            fi
            MAX_SHIFTS="$2"
            shift 2
            ;;
        *)
            echo "Unknown argument: $1"
            exit 1
            ;;
    esac
done

if ! [[ "$MAX_SHIFTS" =~ ^[0-9]+$ ]] || [ "$MAX_SHIFTS" -le 0 ]; then
    echo "Error: max_shifts must be a positive integer."
    exit 1
fi

# Sceglie il riferimento seriale con almeno MAX_SHIFTS righe
SERIAL_OUT=""
for cand in "../results/serial_out1M_m${MAX_SHIFTS}.txt" \
            "../results/serial_out1M_max.txt" \
            "../results/serial_out1M.txt"; do
    if [ -f "$cand" ] && [ "$(wc -l < "$cand")" -ge "$MAX_SHIFTS" ]; then
        SERIAL_OUT="$cand"
        break
    fi
done

if [ ! -f "data1M_noisy.txt" ]; then
    echo "-----* Generating input data via Slurm *-----"
    \rm -f slurm-*.out
    sbatch --wait gen-compile.sh
    cat slurm-*.out
    \rm -f slurm-*.out
fi

if [ -z "$SERIAL_OUT" ]; then
    echo "WARNING: nessun riferimento seriale trovato con >= $MAX_SHIFTS righe (accuratezza saltata)."
fi

LOG_DIR="../results/weak/${IMPL}"
LOG_FILE="${LOG_DIR}/execution-time.log"
mkdir -p "$LOG_DIR"

\rm -f correlogramOut out1M.txt slurm-*.out

NODES_LABEL="${NODES:-1}"
echo -e "\n========== WEAK START | IMPL: ${IMPL} | PROCS: ${PROCS} | NODES: ${NODES_LABEL} | M: ${MAX_SHIFTS} ==========" | tee -a "$LOG_FILE"

for r in {0..9}
do
    TAG="${IMPL}${PROCS}_m${MAX_SHIFTS}_${r}"
    echo "-----* Test ${TAG} *-----" | tee -a "$LOG_FILE"
    \rm -f slurm-*.out

    if [ "$IMPL" = "mpi" ]; then
        sbatch --wait -n "$PROCS" ${NODES:+-N "$NODES"} run-mpi-program.sh "$PROCS" "$TAG" "$MAX_SHIFTS"
    else
        sbatch --wait "run-${IMPL}-program.sh" "$PROCS" "$TAG" "$MAX_SHIFTS"
    fi

    # 1. Prima l'output di SLURM (contiene "Execution time ...")
    if ls slurm-*.out 1> /dev/null 2>&1; then
        cat slurm-*.out | tee -a "$LOG_FILE"
        \rm -f slurm-*.out
    else
        echo "[ERROR] slurm-*.out non trovato!" | tee -a "$LOG_FILE"
    fi

    # 2. Poi l'accuratezza sulle prime MAX_SHIFTS righe (e controllo numero di righe prodotte)
    if [ -f "out1M.txt" ]; then
        OUT_LINES=$(wc -l < out1M.txt)
        if [ "$OUT_LINES" -ne "$MAX_SHIFTS" ]; then
            echo "Accuracy: [ERROR] attese ${MAX_SHIFTS} righe in out1M.txt, trovate ${OUT_LINES} (controlla \$3 nello script SLURM!) --" | tee -a "$LOG_FILE"
        elif [ -n "$SERIAL_OUT" ]; then
            ACCURACY=$(awk -v max_m="$MAX_SHIFTS" '
                NR==FNR { if (FNR <= max_m) a[FNR]=$1; next }
                FNR <= max_m {
                    diff = ($1 > a[FNR] ? $1 - a[FNR] : a[FNR] - $1);
                    if (diff > max_err) max_err = diff;
                    sum_err += diff;
                    sum_sq_err += diff * diff;
                    count++;
                }
                END {
                    if (count == max_m) {
                        mae = sum_err / count;
                        rmse = sqrt(sum_sq_err / count);
                        printf "MaxError: %.6e | MAE: %.6e | RMSE: %.6e", max_err, mae, rmse;
                    } else {
                        printf "N/A";
                    }
                }
            ' "$SERIAL_OUT" out1M.txt)
            echo "Accuracy: ${ACCURACY} --" | tee -a "$LOG_FILE"
        else
            echo "Accuracy: [SKIP] riferimento seriale mancante --" | tee -a "$LOG_FILE"
        fi
    else
        echo "Accuracy: [ERROR] out1M.txt non trovato! --" | tee -a "$LOG_FILE"
    fi

    \rm -f correlogramOut
done

echo "========== WEAK END ==========" | tee -a "$LOG_FILE"

# Opzionale: decommenta quando hai verificato che il primo run va a buon fine
# git add ../results/weak
# git commit -m "auto: weak ${IMPL} P=${PROCS} N=${NODES_LABEL} M=${MAX_SHIFTS}"

echo "-----* End of Job *-----"