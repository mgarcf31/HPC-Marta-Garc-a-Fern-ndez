#include <mpi.h>
#include <stdio.h>

int main(int argc, char **argv)
{
    int rank, size, len, sig, ant;
    char mi_nombre[MPI_MAX_PROCESSOR_NAME], nombre_recibido[MPI_MAX_PROCESSOR_NAME];
    MPI_Status status;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);
    MPI_Get_processor_name(mi_nombre, &len);

    sig = (rank + 1) % size;
    ant = (rank - 1 + size) % size;

    if (rank % 2 == 0)
    {
        MPI_Send(mi_nombre, MPI_MAX_PROCESSOR_NAME, MPI_CHAR, sig, 0, MPI_COMM_WORLD);
        MPI_Recv(nombre_recibido, MPI_MAX_PROCESSOR_NAME, MPI_CHAR, ant, 0, MPI_COMM_WORLD, &status);
    }
    else
    {
        MPI_Recv(nombre_recibido, MPI_MAX_PROCESSOR_NAME, MPI_CHAR, ant, 0, MPI_COMM_WORLD, &status);
        MPI_Send(mi_nombre, MPI_MAX_PROCESSOR_NAME, MPI_CHAR, sig, 0, MPI_COMM_WORLD);
    }

    printf("Proceso %d recibió de %d el nodo: %s\n", rank, ant, nombre_recibido);

    MPI_Finalize();
    return 0;
}