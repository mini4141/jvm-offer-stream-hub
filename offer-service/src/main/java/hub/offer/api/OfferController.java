package hub.offer.api;

import hub.offer.OfferService;
import hub.offer.actors.OfferActorSystem;
import hub.offer.model.OfferView;
import java.math.BigDecimal;
import java.util.Map;
import java.util.concurrent.ThreadLocalRandom;
import org.springframework.http.ResponseEntity;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class OfferController {
    private final OfferService service;
    private final OfferActorSystem actors;
    private final KafkaTemplate<String, String> kafka;
    private final LagService lag;

    public OfferController(OfferService service, OfferActorSystem actors, KafkaTemplate<String, String> kafka, LagService lag) {
        this.service = service;
        this.actors = actors;
        this.kafka = kafka;
        this.lag = lag;
    }

    @GetMapping("/offers/{id}")
    public ResponseEntity<OfferView> get(@PathVariable long id) {
        return service.read(id)
                .map(r -> ResponseEntity.ok().header("X-Source", r.source()).body(r.offer()))
                .orElse(ResponseEntity.notFound().build());
    }

    /** Publishes n updates over a fixed set of offer ids. Used by scripts/burst.sh, locally and in the cloud. */
    @PostMapping("/admin/burst")
    public Map<String, Object> burst(@RequestParam(defaultValue = "5000") int n, @RequestParam(defaultValue = "2000") int ids) {
        ThreadLocalRandom rnd = ThreadLocalRandom.current();
        for (int i = 0; i < n; i++) {
            long id = 1 + (i % ids);
            String json = "{\"id\":%d,\"sku\":\"SKU-%05d\",\"price\":%s,\"stock\":%d}".formatted(
                    id, id, BigDecimal.valueOf(rnd.nextInt(500, 20000), 2), rnd.nextInt(0, 500));
            kafka.send("offers.updated", String.valueOf(id), json);
        }
        kafka.flush();
        return Map.of("published", n);
    }

    @GetMapping("/admin/lag")
    public Map<String, Object> lag() throws Exception {
        return lag.lag("offer-ingest", "offers.updated");
    }

    @PostMapping("/admin/evict/{id}")
    public Map<String, Object> evict(@PathVariable long id) {
        return Map.of("evicted", actors.evict(id));
    }
}
