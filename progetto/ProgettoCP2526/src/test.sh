#!/bin/bash

## how to use:
## 
## ./test.sh <test_type> <number_of_threads>

if [ -z "$1" ] || [ -z "$2" ]; then
    echo "Usage: $0 <test_type> <number_of_threads>"
    echo "Example: $0 omp 4"
    exit 1
fi

SERIAL_OUT="../results/serial_out1M.txt"

mkdir -p ../results/$1
\rm -f correlogramOut out1M.* slurm-*.out

# Assicurati che i dati di input esistano (tramite Slurm)
if [ ! -f "data1M_noisy.txt" ]; then
    echo "-----* Generating input data via Slurm *-----"
    \rm -f slurm-*.out
    sbatch --wait gen-compile.sh
    cat slurm-*.out
    \rm -f slurm-*.out
fi

# Ottieni e mantieni i risultati della versione seriale di riferimento (tramite Slurm)
if [ ! -f "$SERIAL_OUT" ]; then
    echo "-----* Computing serial reference results via Slurm *-----"
    \rm -f slurm-*.out
    sbatch --wait run-serial-program.sh
    cat slurm-*.out
    \rm -f slurm-*.out
    echo "-----* Serial reference saved in $SERIAL_OUT *-----"
fi

out=("${1}${2}"{0..9})
\rm -f correlogramOut out1M.* slurm-*.out

echo -e "\n-----* Test $1 with $2 threads completed *-----" | tee -a ../results/$1/execution-time.log
for i in "${out[@]}"
do
	echo "-----* Test $i *-----"
	sbatch --wait run-$1-program.sh $2 $i

	# Attesa sincronizzazione filesystem NFS/cluster per out1M.txt
	for _ in {1..10}; do
		[ -f "out1M.txt" ] && break
		sleep 0.3
	done

	# Calcolo metriche numeriche di accuratezza rispetto ai risultati seriali
	if [ ! -f "out1M.txt" ]; then
		ACCURACY="[ERROR] out1M.txt non trovato!"
	else
		ACCURACY=$(awk '
			NR==FNR { a[NR]=$1; next }
			{
				diff = ($1 > a[FNR] ? $1 - a[FNR] : a[FNR] - $1);
				if (diff > max_err) max_err = diff;
				sum_err += diff;
				sum_sq_err += diff * diff;
				count++;
			}
			END {
				if (count > 0) {
					mae = sum_err / count;
					rmse = sqrt(sum_sq_err / count);
					printf "MaxError: %.6e | MAE: %.6e | RMSE: %.6e", max_err, mae, rmse;
				} else {
					printf "N/A (nessun dato confrontato)";
				}
			}
		' "$SERIAL_OUT" out1M.txt)
	fi

	echo "Accuracy: $ACCURACY --" | tee -a ../results/$1/execution-time.log

	# Stampa il log dell'esecuzione corrente e salvalo nel log
	if ls slurm-*.out 1> /dev/null 2>&1; then
		cat slurm-*.out | tee -a ../results/$1/execution-time.log
		\rm -f slurm-*.out
	fi

	# Generate Plot al primo test del gruppo
	if [[ "$i" == *0 ]] && [ -f "out1M.txt" ]; then
		gnuplot plot.gp
		[ -f "out1M.png" ] && mv out1M.png ../results/$1/$i.png
	fi

	\rm -f correlogramOut out1M.* 
done

echo "-----* Committing Results *-----"
git add ../results
git commit -m "auto: new ${1} results with ${2} threads"

echo "-----* End of Job *-----"
