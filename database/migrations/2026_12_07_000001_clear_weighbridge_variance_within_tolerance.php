<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

return new class extends Migration
{
    /**
     * Clear variance alerts raised under the old "any difference" rule where the
     * two weighbridges are within the 0.2 t (200 kg) tolerance. Only clears; it
     * never raises new flags on historic loads (pre-go-live loads were migrated
     * with the flag off and are deliberately left quiet).
     */
    public function up(): void
    {
        $ids = DB::table('transport_driver_vehicles')
            ->where('is_weighbridge_variance', 1)
            ->whereRaw('ROUND(ABS(weighbridge_upload_weight - weighbridge_offload_weight), 3) <= 0.2')
            ->pluck('id')
            ->all();

        if ($ids) {
            DB::table('transport_driver_vehicles')->whereIn('id', $ids)->update(['is_weighbridge_variance' => 0]);
        }

        // The ids are logged so the change can be reversed by hand if ever needed.
        Log::info('Weighbridge variance: cleared false alerts within 0.2 t tolerance', ['count' => count($ids), 'ids' => $ids]);
    }

    public function down(): void
    {
        // Not reversible automatically: the cleared ids are in the application log.
    }
};
