<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class TransportDriverVehicle extends Model
{
    /**
     * Weighbridges never agree exactly; SilverGro allows 200 kg either way before
     * a load needs a commercial adjustment (Allan, 3 Dec 2026). Weights are held
     * in tons, so the tolerance is 0.2. Only a difference strictly above it is a
     * variance - any non-zero difference used to raise the alert.
     */
    public const WEIGHBRIDGE_TOLERANCE_TONS = 0.2;

    public static function isWeighbridgeVariance($uploadWeight, $offloadWeight): bool
    {
        return round(abs((float) $uploadWeight - (float) $offloadWeight), 3) > self::WEIGHBRIDGE_TOLERANCE_TONS;
    }

    use HasFactory;

    use SoftDeletes;

    public $fillable = ['transport_trans_id','transport_job_id','regular_driver_id','regular_vehicle_id','weighbridge_upload_weight','weighbridge_offload_weight',
        'is_weighbridge_variance','is_cancelled','date_cancelled','is_loaded','date_loaded','is_onroad','date_onroad',
        'is_delivered','date_delivered','is_transport_scheduled','date_scheduled','is_paid','date_paid','is_payment_overdue',
        'traders_notes','operations_alert_notes','date_payment_overdue','driver_vehicle_loading_number','trailer_reg_1','trailer_reg_2'];



    public function Vehicle(): BelongsTo
    {
        return $this->belongsTo(RegularVehicle::class,'regular_vehicle_id');
    }

    public function Driver(): BelongsTo
    {
        return $this->belongsTo(RegularDriver::class,'regular_driver_id');
    }

    public function TransportTransaction(): BelongsTo
    {
        return $this->belongsTo(TransportTransaction::class,'transport_trans_id');
    }

}
