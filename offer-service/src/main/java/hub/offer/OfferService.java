package hub.offer;

import hub.offer.actors.OfferActorSystem;
import hub.offer.actors.OfferCache;
import hub.offer.model.OfferRepository;
import hub.offer.model.OfferView;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/** Read path: Redis, then the actor, then Postgres. */
@Service
public class OfferService {
    private static final Logger log = LoggerFactory.getLogger(OfferService.class);

    public record Result(OfferView offer, String source) {}

    private final OfferCache cache;
    private final OfferActorSystem actors;
    private final OfferRepository repo;

    public OfferService(OfferCache cache, OfferActorSystem actors, OfferRepository repo) {
        this.cache = cache;
        this.actors = actors;
        this.repo = repo;
    }

    public Optional<Result> read(long id) {
        Optional<OfferView> hit = cache.get(id);
        if (hit.isPresent()) {
            log.info("cache hit offer={} source=redis", id);
            return Optional.of(new Result(hit.get(), "redis"));
        }
        Optional<OfferView> fromActor = actors.lookup(id);
        if (fromActor.isPresent()) {
            cache.put(fromActor.get());
            log.info("cache miss offer={} source=actor", id);
            return Optional.of(new Result(fromActor.get(), "actor"));
        }
        Optional<OfferView> fromDb = repo.findById(id).map(o -> o.toView());
        fromDb.ifPresent(v -> {
            cache.put(v);
            actors.update(v);
            log.info("cache miss offer={} source=postgres", id);
        });
        return fromDb.map(v -> new Result(v, "postgres"));
    }
}
