package hnu.commons.net.ftp;

from std import time.Duration;
from std import math.*;

class DurationUtils {

    /**
     * Tests whether the given Duration is positive (&gt;0).
     *
     * @param duration the value to test
     * @return whether the given Duration is positive (&gt;0).
     */
    static func isPositive(duration :? Duration) : Bool{
        if(duration == None){
            return false;
        }else{
           return (duration.getOrThrow() > Duration.Zero);
        }
    }

    static func toMillisInt( duration : Duration ) : Int32{
        let millis : Int64 = duration.toMilliseconds();

        if(millis >0){
            return min(Int32(millis), Int32.Max);
        }else{
            return max(Int32(millis), Int32.Min);
        }
    }

    static func zeroIfNull( controlIdle :? Duration)  : Duration {
        if(controlIdle == None){
            return Duration.Zero;
        }else{
           return controlIdle.getOrThrow();
        }
    }
}
