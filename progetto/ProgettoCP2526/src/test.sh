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

# Assicurati che i dati di input esistano
if [ ! -f "data1M_noisy.txt" ]; then
    echo "-----* Generating input data *-----"
    gcc -std=c99 -Wall -Wpedantic -O2 gen.c -o gen -lm
    ./gen 2 1000000 data1M
fi

# Ottieni e mantieni i risultati della versione seriale di riferimento
if [ ! -f "$SERIAL_OUT" ]; then
    echo "-----* Computing serial reference results *-----"
    gcc -std=c99 -Wall -Wpedantic -O2 correlogram.c -o correlogram_serial -lm
    ./correlogram_serial data1M_noisy.txt "$SERIAL_OUT" 2048
    \rm -f correlogram_serial
    echo "-----* Serial reference saved in $SERIAL_OUT *-----"
fi

out=("${1}${2}"{0..9})
\rm -f correlogramOut out1M.* slurm-*.out

mkdir -p ../results/$1

for i in "${out[@]}"
do
	echo "-----* Test $i *-----"
	sbatch --wait run-$1-program.sh $2 $i

	# Calcolo metriche numeriche di accuratezza rispetto ai risultati seriali
	if [ ! -f "out1M.txt" ]; then
		echo -e "\e[31m[ERROR]\e[0m out1M.txt non trovato!"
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
					printf "Max Error: %.6e | MAE: %.6e | RMSE: %.6e", max_err, mae, rmse;
				} else {
					printf "N/A (nessun dato confrontato)";
				}
			}
		' "$SERIAL_OUT" out1M.txt)
		echo "-- Accuracy: $ACCURACY --"
	fi

	# Generate Output
	if [[ "$i" == *0 ]]; then
		gnuplot plot.gp
		mv out1M.png ../results/$1/$i.png
	fi
	cat slurm-*.out
	\rm -f correlogramOut out1M.* 
done

echo -e "\n-----* Test $1 with $2 threads completed *-----" | tee -a ../results/$1/execution-time.log
cat slurm-*.out | tee -a ../results/$1/execution-time.log
rm -f slurm-*.out

echo "-----* Committing Results *-----"
git add ../results
git commit -m "auto: new ${1} results with ${2} threads"

echo "-----* End of Job *-----"
