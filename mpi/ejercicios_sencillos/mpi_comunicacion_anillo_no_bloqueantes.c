#include <mpi.h>
#include <stdio.h>

int main(int argc, char **argv)
{
    int rank, size, len, sig, ant;
    char mi_nombre[MPI_MAX_PROCESSOR_NAME], nombre_recibido[MPI_MAX_PROCESSOR_NAME];
    MPI_Request reqs[2];
    MPI_Status statuses[2];

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);
    MPI_Get_processor_name(mi_nombre, &len);

    sig = (rank + 1) % size;
    ant = (rank - 1 + size) % size;

    MPI_Isend(mi_nombre, MPI_MAX_PROCESSOR_NAME, MPI_CHAR, sig, 0, MPI_COMM_WORLD, &reqs[0]);
    MPI_Irecv(nombre_recibido, MPI_MAX_PROCESSOR_NAME, MPI_CHAR, ant, 0, MPI_COMM_WORLD, &reqs[1]);

    MPI_Waitall(2, reqs, statuses);

    printf("Proceso %d recibió de %d el nodo: %s\n", rank, ant, nombre_recibido);

    MPI_Finalize();
    return 0;
}