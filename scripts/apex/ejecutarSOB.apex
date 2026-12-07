SOBTransactionAmountBatch montoBatch = new SOBTransactionAmountBatch();
Id batchId = Database.executeBatch(montoBatch, 200);

System.debug('🚀 Batch de Montos iniciado (ID: ' + batchId + '). Al terminar, ejecuta el de Segmentación.');