#include <mpi.h>
#include <stdio.h>

#define N 4

int main(int argc, char **argv)
{
    int rank, size, i, j;
    int matriz[N][N];
    int blocklens[N], displs[N];
    int total_elem = (N * (N + 1)) / 2;
    int vector_recibido[total_elem];
    MPI_Datatype tipo_triang_sup;
    MPI_Status status;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &rank);
    MPI_Comm_size(MPI_COMM_WORLD, &size);

    if (rank == 0)
    {
        for (i = 0; i < N; i++)
        {
            for (j = 0; j < N; j++)
            {
                matriz[i][j] = i * N + j;
            }
        }

        for (i = 0; i < N; i++)
        {
            blocklens[i] = N - i;
            displs[i] = i * N + i;
        }

        MPI_Type_indexed(N, blocklens, displs, MPI_INT, &tipo_triang_sup);
        MPI_Type_commit(&tipo_triang_sup);

        for (i = 1; i < size; i++)
        {
            MPI_Send(matriz, 1, tipo_triang_sup, i, 0, MPI_COMM_WORLD);
        }

        MPI_Type_free(&tipo_triang_sup);
    }
    else
    {
        MPI_Recv(vector_recibido, total_elem, MPI_INT, 0, 0, MPI_COMM_WORLD, &status);

        printf("Proceso %d recibe triangular superior: ", rank);
        for (i = 0; i < total_elem; i++)
        {
            printf("%3d", vector_recibido[i]);
        }
        printf("\n");
    }

    MPI_Finalize();
    return 0;
}