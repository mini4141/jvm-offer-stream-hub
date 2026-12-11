package hub.offer;

import static org.assertj.core.api.Assertions.assertThat;

import akka.actor.testkit.typed.javadsl.ActorTestKit;
import akka.actor.testkit.typed.javadsl.TestProbe;
import hub.offer.actors.OfferActors;
import hub.offer.model.OfferView;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;

/** Unit: the actor keeps the latest price, refreshes the cache on update and forgets on eviction. */
class OfferActorsTest {
    static final ActorTestKit kit = ActorTestKit.create();

    @AfterAll
    static void down() {
        kit.shutdownTestKit();
    }

    @Test
    void holdsLatestStateAndEvicts() {
        List<OfferView> cached = new ArrayList<>();
        List<Long> evicted = new ArrayList<>();
        var guardian = kit.spawn(OfferActors.guardian(cached::add, evicted::add));
        var probe = kit.<Optional<OfferView>>createTestProbe();
        var evictProbe = kit.<Boolean>createTestProbe();

        guardian.tell(new OfferActors.Update(new OfferView(1, "S1", new BigDecimal("10.00"), 5, Instant.now())));
        guardian.tell(new OfferActors.Update(new OfferView(1, "S1", new BigDecimal("9.50"), 4, Instant.now())));
        guardian.tell(new OfferActors.Lookup(1, probe.ref()));
        assertThat(probe.receiveMessage().orElseThrow().price()).isEqualByComparingTo("9.50");

        guardian.tell(new OfferActors.Evict(1, evictProbe.ref()));
        assertThat(evictProbe.receiveMessage()).isTrue();
        guardian.tell(new OfferActors.Lookup(1, probe.ref()));
        assertThat(probe.receiveMessage()).isEmpty();
        assertThat(evicted).containsExactly(1L);
    }
}
